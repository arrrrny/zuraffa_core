// dart format width=80
part of 'app_failure.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

sealed class AppFailure implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const AppFailure();

  factory AppFailure.network({
    required String message,
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) => NetworkFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    statusCode: statusCode,
    retryAfter: retryAfter,
    requestUri: requestUri,
    reason: reason,
    vendorCode: vendorCode,
    isRetryable: true,
  );

  factory AppFailure.rateLimit({
    required String message,
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) => RateLimitFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    retryAfter: retryAfter,
    scope: scope,
    isRetryable: true,
  );

  factory AppFailure.timeout({
    required String message,
    String? traceId,
    String? code,
  }) => TimeoutFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    isRetryable: true,
  );

  factory AppFailure.boundaryViolation({
    required String message,
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) => BoundaryViolationFailure.fromTrusted(
    message: message,
    violations: violations,
    traceId: traceId,
    code: code,
    isRetryable: false,
  );

  factory AppFailure.cancelled({
    required String message,
    String? traceId,
    String? code,
  }) => CancelledFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    isRetryable: false,
  );

  factory AppFailure.compositeAbort({
    required String message,
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) => CompositeAbortFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    failures: failures,
    attemptedCompensations: attemptedCompensations,
    isRetryable: false,
  );

  factory AppFailure.conflict({
    required String message,
    String? traceId,
    String? code,
  }) => ConflictFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    isRetryable: true,
  );

  factory AppFailure.notFound({
    required String message,
    String? traceId,
    String? code,
  }) => NotFoundFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    isRetryable: false,
  );

  factory AppFailure.policyDenied({
    required String message,
    String? traceId,
    String? code,
  }) => PolicyDeniedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    isRetryable: false,
  );

  factory AppFailure.unauthenticated({
    required String message,
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) => UnauthenticatedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    provider: provider,
    renewalHint: renewalHint,
    isRetryable: false,
  );

  factory AppFailure.storage({
    required String message,
    String? traceId,
    String? code,
  }) => StorageFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    isRetryable: true,
  );

  factory AppFailure.unexpected({
    required String message,
    String? traceId,
    String? code,
  }) => UnexpectedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    isRetryable: false,
  );

  factory AppFailure.syncCursorRejected({
    required String message,
    String? traceId,
    String? code,
  }) => SyncCursorRejectedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    isRetryable: false,
  );

  factory AppFailure.interrupted({
    required String message,
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    zfaCheckJsonValue(partialOutput, path: '/partialOutput');
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId,
      code: code,
      requestId: requestId,
      partialOutput: partialOutput,
      isRetryable: true,
    );
  }

  factory AppFailure.from(
    Object error, [
    StackTrace? stackTrace,
    ZfaFailureClassifier<AppFailure>? classifier,
  ]) {
    if (error is AppFailure) return error;
    final message = error.toString();
    _failureLog.warning(
      'Normalizing a raw error into an AppFailure',
      error,
      stackTrace,
    );
    final classified = classifier?.classify(error, stackTrace);
    if (classified != null) return classified;
    if (error is TimeoutException) {
      return TimeoutFailure.fromTrusted(message: message, isRetryable: true);
    }
    if (_isTransportError(error)) {
      return NetworkFailure.fromTrusted(message: message, isRetryable: true);
    }
    return UnexpectedFailure.fromTrusted(message: message, isRetryable: false);
  }

  static const ZorphyValueDescriptor<AppFailure> descriptor =
      _AppFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  static const String statusCodePointer = '/statusCode';

  static const String retryAfterPointer = '/retryAfter';

  static const String requestUriPointer = '/requestUri';

  static const String reasonPointer = '/reason';

  static const String vendorCodePointer = '/vendorCode';

  static const String scopePointer = '/scope';

  static const String violationsPointer = '/violations';

  static const String failuresPointer = '/failures';

  static const String attemptedCompensationsPointer = '/attemptedCompensations';

  static const String providerPointer = '/provider';

  static const String renewalHintPointer = '/renewalHint';

  static const String requestIdPointer = '/requestId';

  static const String partialOutputPointer = '/partialOutput';

  String get message;
  String? get traceId;
  bool get isRetryable;
  String? get code;
  static bool _isTransportError(Object error) =>
      zfaTransportErrorTypeNames.contains(error.runtimeType.toString());

  static ZorphyBoundaryResult<AppFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'network_failure':
          return NetworkFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'rate_limit_failure':
          return RateLimitFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'timeout_failure':
          return TimeoutFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'boundary_violation_failure':
          return BoundaryViolationFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'cancelled_failure':
          return CancelledFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'composite_abort_failure':
          return CompositeAbortFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'conflict_failure':
          return ConflictFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'not_found_failure':
          return NotFoundFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'policy_denied_failure':
          return PolicyDeniedFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'unauthenticated_failure':
          return UnauthenticatedFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'storage_failure':
          return StorageFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'unexpected_failure':
          return UnexpectedFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'sync_cursor_rejected_failure':
          return SyncCursorRejectedFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'interrupted_failure':
          return InterruptedFailure.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AppFailure>>(
            (value) => BoundaryOk<AppFailure>(value),
            (error) => BoundaryErr<AppFailure>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<AppFailure>(
      targetType: 'AppFailure',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: network_failure, rate_limit_failure, timeout_failure, boundary_violation_failure, cancelled_failure, composite_abort_failure, conflict_failure, not_found_failure, policy_denied_failure, unauthenticated_failure, storage_failure, unexpected_failure, sync_cursor_rejected_failure, interrupted_failure)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
  static ZorphyBoundaryResult<AppFailure> fromJson(Map<String, dynamic> json) {
    return AppFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [AppFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<AppFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<AppFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(message: value as String),
          RateLimitFailure _node => _node.copyWith(message: value as String),
          TimeoutFailure _node => _node.copyWith(message: value as String),
          BoundaryViolationFailure _node => _node.copyWith(
            message: value as String,
          ),
          CancelledFailure _node => _node.copyWith(message: value as String),
          CompositeAbortFailure _node => _node.copyWith(
            message: value as String,
          ),
          ConflictFailure _node => _node.copyWith(message: value as String),
          NotFoundFailure _node => _node.copyWith(message: value as String),
          PolicyDeniedFailure _node => _node.copyWith(message: value as String),
          UnauthenticatedFailure _node => _node.copyWith(
            message: value as String,
          ),
          StorageFailure _node => _node.copyWith(message: value as String),
          UnexpectedFailure _node => _node.copyWith(message: value as String),
          SyncCursorRejectedFailure _node => _node.copyWith(
            message: value as String,
          ),
          InterruptedFailure _node => _node.copyWith(message: value as String),
        },
      ),
      traceIdPointer => ZorphyLens<AppFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(traceId: value as String?),
          RateLimitFailure _node => _node.copyWith(traceId: value as String?),
          TimeoutFailure _node => _node.copyWith(traceId: value as String?),
          BoundaryViolationFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          CancelledFailure _node => _node.copyWith(traceId: value as String?),
          CompositeAbortFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          ConflictFailure _node => _node.copyWith(traceId: value as String?),
          NotFoundFailure _node => _node.copyWith(traceId: value as String?),
          PolicyDeniedFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          UnauthenticatedFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          StorageFailure _node => _node.copyWith(traceId: value as String?),
          UnexpectedFailure _node => _node.copyWith(traceId: value as String?),
          SyncCursorRejectedFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          InterruptedFailure _node => _node.copyWith(traceId: value as String?),
        },
      ),
      isRetryablePointer => ZorphyLens<AppFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(isRetryable: value as bool),
          RateLimitFailure _node => _node.copyWith(isRetryable: value as bool),
          TimeoutFailure _node => _node.copyWith(isRetryable: value as bool),
          BoundaryViolationFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          CancelledFailure _node => _node.copyWith(isRetryable: value as bool),
          CompositeAbortFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          ConflictFailure _node => _node.copyWith(isRetryable: value as bool),
          NotFoundFailure _node => _node.copyWith(isRetryable: value as bool),
          PolicyDeniedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          UnauthenticatedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          StorageFailure _node => _node.copyWith(isRetryable: value as bool),
          UnexpectedFailure _node => _node.copyWith(isRetryable: value as bool),
          SyncCursorRejectedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          InterruptedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
        },
      ),
      codePointer => ZorphyLens<AppFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(code: value as String?),
          RateLimitFailure _node => _node.copyWith(code: value as String?),
          TimeoutFailure _node => _node.copyWith(code: value as String?),
          BoundaryViolationFailure _node => _node.copyWith(
            code: value as String?,
          ),
          CancelledFailure _node => _node.copyWith(code: value as String?),
          CompositeAbortFailure _node => _node.copyWith(code: value as String?),
          ConflictFailure _node => _node.copyWith(code: value as String?),
          NotFoundFailure _node => _node.copyWith(code: value as String?),
          PolicyDeniedFailure _node => _node.copyWith(code: value as String?),
          UnauthenticatedFailure _node => _node.copyWith(
            code: value as String?,
          ),
          StorageFailure _node => _node.copyWith(code: value as String?),
          UnexpectedFailure _node => _node.copyWith(code: value as String?),
          SyncCursorRejectedFailure _node => _node.copyWith(
            code: value as String?,
          ),
          InterruptedFailure _node => _node.copyWith(code: value as String?),
        },
      ),
      statusCodePointer => ZorphyLens<AppFailure, Object?>(
        path: statusCodePointer,
        get: (root) => switch (root) {
          NetworkFailure _node => _node.statusCode,
          _ => null,
        },
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(statusCode: value as int?),
          _ => root,
        },
      ),
      retryAfterPointer => ZorphyLens<AppFailure, Object?>(
        path: retryAfterPointer,
        get: (root) => switch (root) {
          NetworkFailure _node => _node.retryAfter,
          RateLimitFailure _node => _node.retryAfter,
          _ => null,
        },
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(
            retryAfter: value as Duration?,
          ),
          RateLimitFailure _node => _node.copyWith(
            retryAfter: value as Duration?,
          ),
          _ => root,
        },
      ),
      requestUriPointer => ZorphyLens<AppFailure, Object?>(
        path: requestUriPointer,
        get: (root) => switch (root) {
          NetworkFailure _node => _node.requestUri,
          _ => null,
        },
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(requestUri: value as Uri?),
          _ => root,
        },
      ),
      reasonPointer => ZorphyLens<AppFailure, Object?>(
        path: reasonPointer,
        get: (root) => switch (root) {
          NetworkFailure _node => _node.reason,
          _ => null,
        },
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(
            reason: value as NetworkFailureReason?,
          ),
          _ => root,
        },
      ),
      vendorCodePointer => ZorphyLens<AppFailure, Object?>(
        path: vendorCodePointer,
        get: (root) => switch (root) {
          NetworkFailure _node => _node.vendorCode,
          _ => null,
        },
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(vendorCode: value as String?),
          _ => root,
        },
      ),
      scopePointer => ZorphyLens<AppFailure, Object?>(
        path: scopePointer,
        get: (root) => switch (root) {
          RateLimitFailure _node => _node.scope,
          _ => null,
        },
        set: (root, value) => switch (root) {
          RateLimitFailure _node => _node.copyWith(scope: value as String?),
          _ => root,
        },
      ),
      violationsPointer => ZorphyLens<AppFailure, Object?>(
        path: violationsPointer,
        get: (root) => switch (root) {
          BoundaryViolationFailure _node => _node.violations,
          _ => null,
        },
        set: (root, value) => switch (root) {
          BoundaryViolationFailure _node => _node.copyWith(
            violations: value as List<FieldViolation>,
          ),
          _ => root,
        },
      ),
      failuresPointer => ZorphyLens<AppFailure, Object?>(
        path: failuresPointer,
        get: (root) => switch (root) {
          CompositeAbortFailure _node => _node.failures,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CompositeAbortFailure _node => _node.copyWith(
            failures: value as List<AppFailure>,
          ),
          _ => root,
        },
      ),
      attemptedCompensationsPointer => ZorphyLens<AppFailure, Object?>(
        path: attemptedCompensationsPointer,
        get: (root) => switch (root) {
          CompositeAbortFailure _node => _node.attemptedCompensations,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CompositeAbortFailure _node => _node.copyWith(
            attemptedCompensations: value as int,
          ),
          _ => root,
        },
      ),
      providerPointer => ZorphyLens<AppFailure, Object?>(
        path: providerPointer,
        get: (root) => switch (root) {
          UnauthenticatedFailure _node => _node.provider,
          _ => null,
        },
        set: (root, value) => switch (root) {
          UnauthenticatedFailure _node => _node.copyWith(
            provider: value as String?,
          ),
          _ => root,
        },
      ),
      renewalHintPointer => ZorphyLens<AppFailure, Object?>(
        path: renewalHintPointer,
        get: (root) => switch (root) {
          UnauthenticatedFailure _node => _node.renewalHint,
          _ => null,
        },
        set: (root, value) => switch (root) {
          UnauthenticatedFailure _node => _node.copyWith(
            renewalHint: value as String?,
          ),
          _ => root,
        },
      ),
      requestIdPointer => ZorphyLens<AppFailure, Object?>(
        path: requestIdPointer,
        get: (root) => switch (root) {
          InterruptedFailure _node => _node.requestId,
          _ => null,
        },
        set: (root, value) => switch (root) {
          InterruptedFailure _node => _node.copyWith(
            requestId: value as String?,
          ),
          _ => root,
        },
      ),
      partialOutputPointer => ZorphyLens<AppFailure, Object?>(
        path: partialOutputPointer,
        get: (root) => switch (root) {
          InterruptedFailure _node => _node.partialOutput,
          _ => null,
        },
        set: (root, value) => switch (root) {
          InterruptedFailure _node => _node.copyWith(
            partialOutput: value as Map<String, Object?>?,
          ),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class NetworkFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const NetworkFailure({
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

  const NetworkFailure.fromTrusted({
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

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  final int? statusCode;

  final Duration? retryAfter;

  final Uri? requestUri;

  final NetworkFailureReason? reason;

  final String? vendorCode;

  static const NetworkFailureLenses lenses = NetworkFailureLenses();

  static const ZorphyValueDescriptor<NetworkFailure> descriptor =
      _NetworkFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  static const String statusCodePointer = '/statusCode';

  static const String retryAfterPointer = '/retryAfter';

  static const String requestUriPointer = '/requestUri';

  static const String reasonPointer = '/reason';

  static const String vendorCodePointer = '/vendorCode';

  NetworkFailureCopyWith get copyWith => _NetworkFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NetworkFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code &&
        this.statusCode == other.statusCode &&
        this.retryAfter == other.retryAfter &&
        this.requestUri == other.requestUri &&
        this.reason == other.reason &&
        this.vendorCode == other.vendorCode;
  }

  @override
  int get hashCode => Object.hashAll([
    message,
    traceId,
    isRetryable,
    code,
    statusCode,
    retryAfter,
    requestUri,
    reason,
    vendorCode,
  ]);

  @override
  String toString() =>
      'NetworkFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code}, statusCode: ${statusCode}, retryAfter: ${retryAfter}, requestUri: ${requestUri}, reason: ${reason}, vendorCode: ${vendorCode})';

  static ZorphyBoundaryResult<NetworkFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<NetworkFailure>(
        targetType: 'NetworkFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'statusCode',
          'retryAfter',
          'requestUri',
          'reason',
          'vendorCode',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    final Object? raw_statusCode = rawMap['statusCode'];
    int? _statusCode;
    if (raw_statusCode != null) {
      _statusCode = _boundaryAs<int>(
        raw_statusCode,
        statusCodePointer,
        violations,
      );
    }
    final Object? raw_retryAfter = rawMap['retryAfter'];
    Duration? _retryAfter;
    if (raw_retryAfter != null) {
      _retryAfter = ZorphyPatchWire.asDuration(
        raw_retryAfter,
        retryAfterPointer,
        violations,
      );
    }
    final Object? raw_requestUri = rawMap['requestUri'];
    Uri? _requestUri;
    if (raw_requestUri != null) {
      _requestUri = _boundaryUri(raw_requestUri, requestUriPointer, violations);
    }
    final Object? raw_reason = rawMap['reason'];
    NetworkFailureReason? _reason;
    if (raw_reason != null) {
      _reason = ZorphyPatchWire.enumByName<NetworkFailureReason>(
        NetworkFailureReason.values,
        raw_reason,
        reasonPointer,
        violations,
      );
    }
    final Object? raw_vendorCode = rawMap['vendorCode'];
    String? _vendorCode;
    if (raw_vendorCode != null) {
      _vendorCode = _boundaryAs<String>(
        raw_vendorCode,
        vendorCodePointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<NetworkFailure>(
        targetType: 'NetworkFailure',
        violations: violations,
      );
    }
    return BoundaryOk<NetworkFailure>(
      NetworkFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
        statusCode: _statusCode,
        retryAfter: _retryAfter,
        requestUri: _requestUri,
        reason: _reason,
        vendorCode: _vendorCode,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding NetworkFailure',
      );
    }
    final map = <String, Object?>{'kind': 'network_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    final _statusCode = this.statusCode;
    if (_statusCode != null) {
      map['statusCode'] = _statusCode;
    }
    final _retryAfter = this.retryAfter;
    if (_retryAfter != null) {
      map['retryAfter'] = _retryAfter.inMicroseconds;
    }
    final _requestUri = this.requestUri;
    if (_requestUri != null) {
      map['requestUri'] = _requestUri.toString();
    }
    final _reason = this.reason;
    if (_reason != null) {
      map['reason'] = EnumName(_reason).name;
    }
    final _vendorCode = this.vendorCode;
    if (_vendorCode != null) {
      map['vendorCode'] = _vendorCode;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return true;
  }

  static ZorphyBoundaryResult<NetworkFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return NetworkFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [NetworkFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<NetworkFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<NetworkFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<NetworkFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<NetworkFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<NetworkFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      statusCodePointer => ZorphyLens<NetworkFailure, Object?>(
        path: statusCodePointer,
        get: (root) => root.statusCode,
        set: (root, value) => root.copyWith(statusCode: value as int?),
      ),
      retryAfterPointer => ZorphyLens<NetworkFailure, Object?>(
        path: retryAfterPointer,
        get: (root) => root.retryAfter,
        set: (root, value) => root.copyWith(retryAfter: value as Duration?),
      ),
      requestUriPointer => ZorphyLens<NetworkFailure, Object?>(
        path: requestUriPointer,
        get: (root) => root.requestUri,
        set: (root, value) => root.copyWith(requestUri: value as Uri?),
      ),
      reasonPointer => ZorphyLens<NetworkFailure, Object?>(
        path: reasonPointer,
        get: (root) => root.reason,
        set: (root, value) =>
            root.copyWith(reason: value as NetworkFailureReason?),
      ),
      vendorCodePointer => ZorphyLens<NetworkFailure, Object?>(
        path: vendorCodePointer,
        get: (root) => root.vendorCode,
        set: (root, value) => root.copyWith(vendorCode: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class NetworkFailureCopyWith {
  NetworkFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
    Object? statusCode = _sentinel,
    Object? retryAfter = _sentinel,
    Object? requestUri = _sentinel,
    Object? reason = _sentinel,
    Object? vendorCode = _sentinel,
  });
}

final class _NetworkFailureCopyWith implements NetworkFailureCopyWith {
  const _NetworkFailureCopyWith(this._value);

  final NetworkFailure _value;

  @override
  NetworkFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
    Object? statusCode = _sentinel,
    Object? retryAfter = _sentinel,
    Object? requestUri = _sentinel,
    Object? reason = _sentinel,
    Object? vendorCode = _sentinel,
  }) {
    _value;
    return NetworkFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
      statusCode: _zorphyCopyWithIdentical(statusCode, _sentinel)
          ? _value.statusCode
          : statusCode as int?,
      retryAfter: _zorphyCopyWithIdentical(retryAfter, _sentinel)
          ? _value.retryAfter
          : retryAfter as Duration?,
      requestUri: _zorphyCopyWithIdentical(requestUri, _sentinel)
          ? _value.requestUri
          : requestUri as Uri?,
      reason: _zorphyCopyWithIdentical(reason, _sentinel)
          ? _value.reason
          : reason as NetworkFailureReason?,
      vendorCode: _zorphyCopyWithIdentical(vendorCode, _sentinel)
          ? _value.vendorCode
          : vendorCode as String?,
    );
  }
}

final class RateLimitFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const RateLimitFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
    this.retryAfter,
    this.scope,
  });

  const RateLimitFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
    this.retryAfter,
    this.scope,
  });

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

  static const RateLimitFailureLenses lenses = RateLimitFailureLenses();

  static const ZorphyValueDescriptor<RateLimitFailure> descriptor =
      _RateLimitFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  static const String retryAfterPointer = '/retryAfter';

  static const String scopePointer = '/scope';

  RateLimitFailureCopyWith get copyWith => _RateLimitFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RateLimitFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code &&
        this.retryAfter == other.retryAfter &&
        this.scope == other.scope;
  }

  @override
  int get hashCode =>
      Object.hashAll([message, traceId, isRetryable, code, retryAfter, scope]);

  @override
  String toString() =>
      'RateLimitFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code}, retryAfter: ${retryAfter}, scope: ${scope})';

  static ZorphyBoundaryResult<RateLimitFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<RateLimitFailure>(
        targetType: 'RateLimitFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'retryAfter',
          'scope',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    final Object? raw_retryAfter = rawMap['retryAfter'];
    Duration? _retryAfter;
    if (raw_retryAfter != null) {
      _retryAfter = ZorphyPatchWire.asDuration(
        raw_retryAfter,
        retryAfterPointer,
        violations,
      );
    }
    final Object? raw_scope = rawMap['scope'];
    String? _scope;
    if (raw_scope != null) {
      _scope = _boundaryAs<String>(raw_scope, scopePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<RateLimitFailure>(
        targetType: 'RateLimitFailure',
        violations: violations,
      );
    }
    return BoundaryOk<RateLimitFailure>(
      RateLimitFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
        retryAfter: _retryAfter,
        scope: _scope,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding RateLimitFailure',
      );
    }
    final map = <String, Object?>{'kind': 'rate_limit_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    final _retryAfter = this.retryAfter;
    if (_retryAfter != null) {
      map['retryAfter'] = _retryAfter.inMicroseconds;
    }
    final _scope = this.scope;
    if (_scope != null) {
      map['scope'] = _scope;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return true;
  }

  static ZorphyBoundaryResult<RateLimitFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return RateLimitFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [RateLimitFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<RateLimitFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<RateLimitFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<RateLimitFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<RateLimitFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<RateLimitFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      retryAfterPointer => ZorphyLens<RateLimitFailure, Object?>(
        path: retryAfterPointer,
        get: (root) => root.retryAfter,
        set: (root, value) => root.copyWith(retryAfter: value as Duration?),
      ),
      scopePointer => ZorphyLens<RateLimitFailure, Object?>(
        path: scopePointer,
        get: (root) => root.scope,
        set: (root, value) => root.copyWith(scope: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class RateLimitFailureCopyWith {
  RateLimitFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
    Object? retryAfter = _sentinel,
    Object? scope = _sentinel,
  });
}

final class _RateLimitFailureCopyWith implements RateLimitFailureCopyWith {
  const _RateLimitFailureCopyWith(this._value);

  final RateLimitFailure _value;

  @override
  RateLimitFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
    Object? retryAfter = _sentinel,
    Object? scope = _sentinel,
  }) {
    _value;
    return RateLimitFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
      retryAfter: _zorphyCopyWithIdentical(retryAfter, _sentinel)
          ? _value.retryAfter
          : retryAfter as Duration?,
      scope: _zorphyCopyWithIdentical(scope, _sentinel)
          ? _value.scope
          : scope as String?,
    );
  }
}

final class TimeoutFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const TimeoutFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });

  const TimeoutFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  static const TimeoutFailureLenses lenses = TimeoutFailureLenses();

  static const ZorphyValueDescriptor<TimeoutFailure> descriptor =
      _TimeoutFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  TimeoutFailureCopyWith get copyWith => _TimeoutFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TimeoutFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'TimeoutFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

  static ZorphyBoundaryResult<TimeoutFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<TimeoutFailure>(
        targetType: 'TimeoutFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<TimeoutFailure>(
        targetType: 'TimeoutFailure',
        violations: violations,
      );
    }
    return BoundaryOk<TimeoutFailure>(
      TimeoutFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding TimeoutFailure',
      );
    }
    final map = <String, Object?>{'kind': 'timeout_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return true;
  }

  static ZorphyBoundaryResult<TimeoutFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return TimeoutFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [TimeoutFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<TimeoutFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<TimeoutFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<TimeoutFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<TimeoutFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<TimeoutFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class TimeoutFailureCopyWith {
  TimeoutFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
  });
}

final class _TimeoutFailureCopyWith implements TimeoutFailureCopyWith {
  const _TimeoutFailureCopyWith(this._value);

  final TimeoutFailure _value;

  @override
  TimeoutFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
  }) {
    _value;
    return TimeoutFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
    );
  }
}

final class BoundaryViolationFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const BoundaryViolationFailure({
    required this.message,
    required this.violations,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  BoundaryViolationFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
    required List<FieldViolation> violations,
  }) : violations = List<FieldViolation>.unmodifiable(violations);

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  final List<FieldViolation> violations;

  static const BoundaryViolationFailureLenses lenses =
      BoundaryViolationFailureLenses();

  static const ZorphyValueDescriptor<BoundaryViolationFailure> descriptor =
      _BoundaryViolationFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String violationsPointer = '/violations';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  BoundaryViolationFailureCopyWith get copyWith =>
      _BoundaryViolationFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BoundaryViolationFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code &&
        ZorphyCollections.equals(this.violations, other.violations);
  }

  @override
  int get hashCode => Object.hashAll([
    message,
    traceId,
    isRetryable,
    code,
    ZorphyCollections.hash(violations),
  ]);

  @override
  String toString() =>
      'BoundaryViolationFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code}, violations: ${violations})';

  static ZorphyBoundaryResult<BoundaryViolationFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<BoundaryViolationFailure>(
        targetType: 'BoundaryViolationFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'violations',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_violations = rawMap['violations'];
    List<FieldViolation>? _violations;
    final list_violations = _boundaryList(
      raw_violations,
      violationsPointer,
      violations,
    );
    if (list_violations != null) {
      final decoded_violations = <FieldViolation>[];
      for (var i = 0; i < list_violations.length; i++) {
        final path_violations = violationsPointer + '[$i]';
        final element_violations = _boundaryAs<FieldViolation>(
          list_violations[i],
          path_violations,
          violations,
        );
        if (element_violations != null) {
          decoded_violations.add(element_violations);
        }
      }
      _violations = decoded_violations;
    }
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<BoundaryViolationFailure>(
        targetType: 'BoundaryViolationFailure',
        violations: violations,
      );
    }
    return BoundaryOk<BoundaryViolationFailure>(
      BoundaryViolationFailure.fromTrusted(
        message: _message!,
        violations: _violations!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding BoundaryViolationFailure',
      );
    }
    final map = <String, Object?>{'kind': 'boundary_violation_failure'};
    map['message'] = this.message;
    map['violations'] = this.violations;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return false;
  }

  static ZorphyBoundaryResult<BoundaryViolationFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return BoundaryViolationFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [BoundaryViolationFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<BoundaryViolationFailure, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      messagePointer => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      violationsPointer => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: violationsPointer,
        get: (root) => root.violations,
        set: (root, value) =>
            root.copyWith(violations: value as List<FieldViolation>),
      ),
      traceIdPointer => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class BoundaryViolationFailureCopyWith {
  BoundaryViolationFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
    List<FieldViolation>? violations,
  });
}

final class _BoundaryViolationFailureCopyWith
    implements BoundaryViolationFailureCopyWith {
  const _BoundaryViolationFailureCopyWith(this._value);

  final BoundaryViolationFailure _value;

  @override
  BoundaryViolationFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
    Object? violations,
  }) {
    _value;
    return BoundaryViolationFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
      violations: violations == null
          ? _value.violations
          : violations as List<FieldViolation>,
    );
  }
}

final class CancelledFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const CancelledFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  const CancelledFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  static const CancelledFailureLenses lenses = CancelledFailureLenses();

  static const ZorphyValueDescriptor<CancelledFailure> descriptor =
      _CancelledFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  CancelledFailureCopyWith get copyWith => _CancelledFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CancelledFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'CancelledFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

  static ZorphyBoundaryResult<CancelledFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<CancelledFailure>(
        targetType: 'CancelledFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<CancelledFailure>(
        targetType: 'CancelledFailure',
        violations: violations,
      );
    }
    return BoundaryOk<CancelledFailure>(
      CancelledFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding CancelledFailure',
      );
    }
    final map = <String, Object?>{'kind': 'cancelled_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return false;
  }

  static ZorphyBoundaryResult<CancelledFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return CancelledFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CancelledFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CancelledFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<CancelledFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<CancelledFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<CancelledFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<CancelledFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class CancelledFailureCopyWith {
  CancelledFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
  });
}

final class _CancelledFailureCopyWith implements CancelledFailureCopyWith {
  const _CancelledFailureCopyWith(this._value);

  final CancelledFailure _value;

  @override
  CancelledFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
  }) {
    _value;
    return CancelledFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
    );
  }
}

final class CompositeAbortFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const CompositeAbortFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
    required this.failures,
    required this.attemptedCompensations,
  });

  CompositeAbortFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
    required List<AppFailure> failures,
    required this.attemptedCompensations,
  }) : failures = List<AppFailure>.unmodifiable(failures);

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

  static const CompositeAbortFailureLenses lenses =
      CompositeAbortFailureLenses();

  static const ZorphyValueDescriptor<CompositeAbortFailure> descriptor =
      _CompositeAbortFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  static const String failuresPointer = '/failures';

  static const String attemptedCompensationsPointer = '/attemptedCompensations';

  CompositeAbortFailureCopyWith get copyWith =>
      _CompositeAbortFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CompositeAbortFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code &&
        ZorphyCollections.equals(this.failures, other.failures) &&
        this.attemptedCompensations == other.attemptedCompensations;
  }

  @override
  int get hashCode => Object.hashAll([
    message,
    traceId,
    isRetryable,
    code,
    ZorphyCollections.hash(failures),
    attemptedCompensations,
  ]);

  @override
  String toString() =>
      'CompositeAbortFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code}, failures: ${failures}, attemptedCompensations: ${attemptedCompensations})';

  static ZorphyBoundaryResult<CompositeAbortFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<CompositeAbortFailure>(
        targetType: 'CompositeAbortFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'failures',
          'attemptedCompensations',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    final Object? raw_failures = rawMap['failures'];
    List<AppFailure>? _failures;
    final list_failures = _boundaryList(
      raw_failures,
      failuresPointer,
      violations,
    );
    if (list_failures != null) {
      final decoded_failures = <AppFailure>[];
      for (var i = 0; i < list_failures.length; i++) {
        final path_failures = failuresPointer + '[$i]';
        final element_failures = _boundaryObject(
          list_failures[i],
          path_failures,
          violations,
        );
        if (element_failures != null) {
          AppFailure.fromWire(
            element_failures,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_failures.add(value),
            (error) => violations.addAll(
              _boundaryPrefix(error.violations, path_failures),
            ),
          );
        }
      }
      _failures = decoded_failures;
    }
    final Object? raw_attemptedCompensations = rawMap['attemptedCompensations'];
    final int? _attemptedCompensations = _boundaryAs<int>(
      raw_attemptedCompensations,
      attemptedCompensationsPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<CompositeAbortFailure>(
        targetType: 'CompositeAbortFailure',
        violations: violations,
      );
    }
    return BoundaryOk<CompositeAbortFailure>(
      CompositeAbortFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
        failures: _failures!,
        attemptedCompensations: _attemptedCompensations!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding CompositeAbortFailure',
      );
    }
    final map = <String, Object?>{'kind': 'composite_abort_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    map['failures'] = this.failures
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    map['attemptedCompensations'] = this.attemptedCompensations;
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return false;
  }

  static ZorphyBoundaryResult<CompositeAbortFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return CompositeAbortFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CompositeAbortFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CompositeAbortFailure, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      messagePointer => ZorphyLens<CompositeAbortFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<CompositeAbortFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<CompositeAbortFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<CompositeAbortFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      failuresPointer => ZorphyLens<CompositeAbortFailure, Object?>(
        path: failuresPointer,
        get: (root) => root.failures,
        set: (root, value) =>
            root.copyWith(failures: value as List<AppFailure>),
      ),
      attemptedCompensationsPointer =>
        ZorphyLens<CompositeAbortFailure, Object?>(
          path: attemptedCompensationsPointer,
          get: (root) => root.attemptedCompensations,
          set: (root, value) =>
              root.copyWith(attemptedCompensations: value as int),
        ),
      _ => null,
    };
  }
}

abstract interface class CompositeAbortFailureCopyWith {
  CompositeAbortFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
    List<AppFailure>? failures,
    int? attemptedCompensations,
  });
}

final class _CompositeAbortFailureCopyWith
    implements CompositeAbortFailureCopyWith {
  const _CompositeAbortFailureCopyWith(this._value);

  final CompositeAbortFailure _value;

  @override
  CompositeAbortFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
    Object? failures,
    Object? attemptedCompensations,
  }) {
    _value;
    return CompositeAbortFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
      failures: failures == null
          ? _value.failures
          : failures as List<AppFailure>,
      attemptedCompensations: attemptedCompensations == null
          ? _value.attemptedCompensations
          : attemptedCompensations as int,
    );
  }
}

final class ConflictFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ConflictFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });

  const ConflictFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  static const ConflictFailureLenses lenses = ConflictFailureLenses();

  static const ZorphyValueDescriptor<ConflictFailure> descriptor =
      _ConflictFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  ConflictFailureCopyWith get copyWith => _ConflictFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ConflictFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'ConflictFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

  static ZorphyBoundaryResult<ConflictFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<ConflictFailure>(
        targetType: 'ConflictFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ConflictFailure>(
        targetType: 'ConflictFailure',
        violations: violations,
      );
    }
    return BoundaryOk<ConflictFailure>(
      ConflictFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ConflictFailure',
      );
    }
    final map = <String, Object?>{'kind': 'conflict_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return true;
  }

  static ZorphyBoundaryResult<ConflictFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return ConflictFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ConflictFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ConflictFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<ConflictFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<ConflictFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<ConflictFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<ConflictFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class ConflictFailureCopyWith {
  ConflictFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
  });
}

final class _ConflictFailureCopyWith implements ConflictFailureCopyWith {
  const _ConflictFailureCopyWith(this._value);

  final ConflictFailure _value;

  @override
  ConflictFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
  }) {
    _value;
    return ConflictFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
    );
  }
}

final class NotFoundFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const NotFoundFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  const NotFoundFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  static const NotFoundFailureLenses lenses = NotFoundFailureLenses();

  static const ZorphyValueDescriptor<NotFoundFailure> descriptor =
      _NotFoundFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  NotFoundFailureCopyWith get copyWith => _NotFoundFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotFoundFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'NotFoundFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

  static ZorphyBoundaryResult<NotFoundFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<NotFoundFailure>(
        targetType: 'NotFoundFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<NotFoundFailure>(
        targetType: 'NotFoundFailure',
        violations: violations,
      );
    }
    return BoundaryOk<NotFoundFailure>(
      NotFoundFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding NotFoundFailure',
      );
    }
    final map = <String, Object?>{'kind': 'not_found_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return false;
  }

  static ZorphyBoundaryResult<NotFoundFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return NotFoundFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [NotFoundFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<NotFoundFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<NotFoundFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<NotFoundFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<NotFoundFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<NotFoundFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class NotFoundFailureCopyWith {
  NotFoundFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
  });
}

final class _NotFoundFailureCopyWith implements NotFoundFailureCopyWith {
  const _NotFoundFailureCopyWith(this._value);

  final NotFoundFailure _value;

  @override
  NotFoundFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
  }) {
    _value;
    return NotFoundFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
    );
  }
}

final class PolicyDeniedFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const PolicyDeniedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  const PolicyDeniedFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  static const PolicyDeniedFailureLenses lenses = PolicyDeniedFailureLenses();

  static const ZorphyValueDescriptor<PolicyDeniedFailure> descriptor =
      _PolicyDeniedFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  PolicyDeniedFailureCopyWith get copyWith =>
      _PolicyDeniedFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PolicyDeniedFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'PolicyDeniedFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

  static ZorphyBoundaryResult<PolicyDeniedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<PolicyDeniedFailure>(
        targetType: 'PolicyDeniedFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<PolicyDeniedFailure>(
        targetType: 'PolicyDeniedFailure',
        violations: violations,
      );
    }
    return BoundaryOk<PolicyDeniedFailure>(
      PolicyDeniedFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding PolicyDeniedFailure',
      );
    }
    final map = <String, Object?>{'kind': 'policy_denied_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return false;
  }

  static ZorphyBoundaryResult<PolicyDeniedFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return PolicyDeniedFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [PolicyDeniedFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<PolicyDeniedFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<PolicyDeniedFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<PolicyDeniedFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<PolicyDeniedFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<PolicyDeniedFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class PolicyDeniedFailureCopyWith {
  PolicyDeniedFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
  });
}

final class _PolicyDeniedFailureCopyWith
    implements PolicyDeniedFailureCopyWith {
  const _PolicyDeniedFailureCopyWith(this._value);

  final PolicyDeniedFailure _value;

  @override
  PolicyDeniedFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
  }) {
    _value;
    return PolicyDeniedFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
    );
  }
}

final class UnauthenticatedFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const UnauthenticatedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
    this.provider,
    this.renewalHint,
  });

  const UnauthenticatedFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
    this.provider,
    this.renewalHint,
  });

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

  static const UnauthenticatedFailureLenses lenses =
      UnauthenticatedFailureLenses();

  static const ZorphyValueDescriptor<UnauthenticatedFailure> descriptor =
      _UnauthenticatedFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  static const String providerPointer = '/provider';

  static const String renewalHintPointer = '/renewalHint';

  UnauthenticatedFailureCopyWith get copyWith =>
      _UnauthenticatedFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UnauthenticatedFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code &&
        this.provider == other.provider &&
        this.renewalHint == other.renewalHint;
  }

  @override
  int get hashCode => Object.hashAll([
    message,
    traceId,
    isRetryable,
    code,
    provider,
    renewalHint,
  ]);

  @override
  String toString() =>
      'UnauthenticatedFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code}, provider: ${provider}, renewalHint: ${renewalHint})';

  static ZorphyBoundaryResult<UnauthenticatedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<UnauthenticatedFailure>(
        targetType: 'UnauthenticatedFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'provider',
          'renewalHint',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    final Object? raw_provider = rawMap['provider'];
    String? _provider;
    if (raw_provider != null) {
      _provider = _boundaryAs<String>(
        raw_provider,
        providerPointer,
        violations,
      );
    }
    final Object? raw_renewalHint = rawMap['renewalHint'];
    String? _renewalHint;
    if (raw_renewalHint != null) {
      _renewalHint = _boundaryAs<String>(
        raw_renewalHint,
        renewalHintPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<UnauthenticatedFailure>(
        targetType: 'UnauthenticatedFailure',
        violations: violations,
      );
    }
    return BoundaryOk<UnauthenticatedFailure>(
      UnauthenticatedFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
        provider: _provider,
        renewalHint: _renewalHint,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding UnauthenticatedFailure',
      );
    }
    final map = <String, Object?>{'kind': 'unauthenticated_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    final _provider = this.provider;
    if (_provider != null) {
      map['provider'] = _provider;
    }
    final _renewalHint = this.renewalHint;
    if (_renewalHint != null) {
      map['renewalHint'] = _renewalHint;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return false;
  }

  static ZorphyBoundaryResult<UnauthenticatedFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return UnauthenticatedFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [UnauthenticatedFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<UnauthenticatedFailure, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      messagePointer => ZorphyLens<UnauthenticatedFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<UnauthenticatedFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<UnauthenticatedFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<UnauthenticatedFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      providerPointer => ZorphyLens<UnauthenticatedFailure, Object?>(
        path: providerPointer,
        get: (root) => root.provider,
        set: (root, value) => root.copyWith(provider: value as String?),
      ),
      renewalHintPointer => ZorphyLens<UnauthenticatedFailure, Object?>(
        path: renewalHintPointer,
        get: (root) => root.renewalHint,
        set: (root, value) => root.copyWith(renewalHint: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class UnauthenticatedFailureCopyWith {
  UnauthenticatedFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
    Object? provider = _sentinel,
    Object? renewalHint = _sentinel,
  });
}

final class _UnauthenticatedFailureCopyWith
    implements UnauthenticatedFailureCopyWith {
  const _UnauthenticatedFailureCopyWith(this._value);

  final UnauthenticatedFailure _value;

  @override
  UnauthenticatedFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
    Object? provider = _sentinel,
    Object? renewalHint = _sentinel,
  }) {
    _value;
    return UnauthenticatedFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
      provider: _zorphyCopyWithIdentical(provider, _sentinel)
          ? _value.provider
          : provider as String?,
      renewalHint: _zorphyCopyWithIdentical(renewalHint, _sentinel)
          ? _value.renewalHint
          : renewalHint as String?,
    );
  }
}

final class StorageFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const StorageFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });

  const StorageFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
  });

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  static const StorageFailureLenses lenses = StorageFailureLenses();

  static const ZorphyValueDescriptor<StorageFailure> descriptor =
      _StorageFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  StorageFailureCopyWith get copyWith => _StorageFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StorageFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'StorageFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

  static ZorphyBoundaryResult<StorageFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<StorageFailure>(
        targetType: 'StorageFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<StorageFailure>(
        targetType: 'StorageFailure',
        violations: violations,
      );
    }
    return BoundaryOk<StorageFailure>(
      StorageFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding StorageFailure',
      );
    }
    final map = <String, Object?>{'kind': 'storage_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return true;
  }

  static ZorphyBoundaryResult<StorageFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return StorageFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [StorageFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<StorageFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<StorageFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<StorageFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<StorageFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<StorageFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class StorageFailureCopyWith {
  StorageFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
  });
}

final class _StorageFailureCopyWith implements StorageFailureCopyWith {
  const _StorageFailureCopyWith(this._value);

  final StorageFailure _value;

  @override
  StorageFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
  }) {
    _value;
    return StorageFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
    );
  }
}

final class UnexpectedFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const UnexpectedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  const UnexpectedFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  static const UnexpectedFailureLenses lenses = UnexpectedFailureLenses();

  static const ZorphyValueDescriptor<UnexpectedFailure> descriptor =
      _UnexpectedFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  UnexpectedFailureCopyWith get copyWith => _UnexpectedFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UnexpectedFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'UnexpectedFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

  static ZorphyBoundaryResult<UnexpectedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<UnexpectedFailure>(
        targetType: 'UnexpectedFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<UnexpectedFailure>(
        targetType: 'UnexpectedFailure',
        violations: violations,
      );
    }
    return BoundaryOk<UnexpectedFailure>(
      UnexpectedFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding UnexpectedFailure',
      );
    }
    final map = <String, Object?>{'kind': 'unexpected_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return false;
  }

  static ZorphyBoundaryResult<UnexpectedFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return UnexpectedFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [UnexpectedFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<UnexpectedFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<UnexpectedFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<UnexpectedFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<UnexpectedFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<UnexpectedFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class UnexpectedFailureCopyWith {
  UnexpectedFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
  });
}

final class _UnexpectedFailureCopyWith implements UnexpectedFailureCopyWith {
  const _UnexpectedFailureCopyWith(this._value);

  final UnexpectedFailure _value;

  @override
  UnexpectedFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
  }) {
    _value;
    return UnexpectedFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
    );
  }
}

final class SyncCursorRejectedFailure extends AppFailure
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const SyncCursorRejectedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  const SyncCursorRejectedFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = false,
    this.code,
  });

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  static const SyncCursorRejectedFailureLenses lenses =
      SyncCursorRejectedFailureLenses();

  static const ZorphyValueDescriptor<SyncCursorRejectedFailure> descriptor =
      _SyncCursorRejectedFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  SyncCursorRejectedFailureCopyWith get copyWith =>
      _SyncCursorRejectedFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SyncCursorRejectedFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'SyncCursorRejectedFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

  static ZorphyBoundaryResult<SyncCursorRejectedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<SyncCursorRejectedFailure>(
        targetType: 'SyncCursorRejectedFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<SyncCursorRejectedFailure>(
        targetType: 'SyncCursorRejectedFailure',
        violations: violations,
      );
    }
    return BoundaryOk<SyncCursorRejectedFailure>(
      SyncCursorRejectedFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding SyncCursorRejectedFailure',
      );
    }
    final map = <String, Object?>{'kind': 'sync_cursor_rejected_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return false;
  }

  static ZorphyBoundaryResult<SyncCursorRejectedFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return SyncCursorRejectedFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [SyncCursorRejectedFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<SyncCursorRejectedFailure, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      messagePointer => ZorphyLens<SyncCursorRejectedFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<SyncCursorRejectedFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<SyncCursorRejectedFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<SyncCursorRejectedFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class SyncCursorRejectedFailureCopyWith {
  SyncCursorRejectedFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
  });
}

final class _SyncCursorRejectedFailureCopyWith
    implements SyncCursorRejectedFailureCopyWith {
  const _SyncCursorRejectedFailureCopyWith(this._value);

  final SyncCursorRejectedFailure _value;

  @override
  SyncCursorRejectedFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
  }) {
    _value;
    return SyncCursorRejectedFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
    );
  }
}

final class InterruptedFailure extends AppFailure
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const InterruptedFailure({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
    this.requestId,
    this.partialOutput,
  });

  InterruptedFailure.fromTrusted({
    required this.message,
    this.traceId,
    this.isRetryable = true,
    this.code,
    this.requestId,
    Map<String, Object?>? partialOutput,
  }) : partialOutput = partialOutput == null
           ? null
           : Map<String, Object?>.unmodifiable(partialOutput);

  @override
  final String message;

  @override
  final String? traceId;

  @override
  final bool isRetryable;

  @override
  final String? code;

  final String? requestId;

  final Map<String, Object?>? partialOutput;

  static const InterruptedFailureLenses lenses = InterruptedFailureLenses();

  static const ZorphyValueDescriptor<InterruptedFailure> descriptor =
      _InterruptedFailureDescriptor._();

  static const String messagePointer = '/message';

  static const String traceIdPointer = '/traceId';

  static const String isRetryablePointer = '/isRetryable';

  static const String codePointer = '/code';

  static const String requestIdPointer = '/requestId';

  static const String partialOutputPointer = '/partialOutput';

  InterruptedFailureCopyWith get copyWith => _InterruptedFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is InterruptedFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code &&
        this.requestId == other.requestId &&
        ZorphyCollections.equals(this.partialOutput, other.partialOutput);
  }

  @override
  int get hashCode => Object.hashAll([
    message,
    traceId,
    isRetryable,
    code,
    requestId,
    ZorphyCollections.hash(partialOutput),
  ]);

  @override
  String toString() =>
      'InterruptedFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code}, requestId: ${requestId}, partialOutput: ${partialOutput})';

  static ZorphyBoundaryResult<InterruptedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    final persistedVersion = rawMap['schemaVersion'] ?? 1;
    if (persistedVersion is! int) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion > 1) {
      violations.add(
        FieldViolation(
          path: '/schemaVersion',
          expected: 'int <= 1',
          actual: _boundaryDescribe(persistedVersion),
        ),
      );
    } else if (persistedVersion < 1) {
      rawMap = rawMap;
    }
    if (rawMap.containsKey('schemaVersion')) {
      rawMap = Map<String, Object?>.of(rawMap)..remove('schemaVersion');
    }
    if (depth > maxDepth) {
      return BoundaryErr<InterruptedFailure>(
        targetType: 'InterruptedFailure',
        violations: <FieldViolation>[
          FieldViolation(
            path: '',
            expected: 'depth <= $maxDepth',
            actual: 'depth $depth',
            code: 'max_depth_exceeded',
          ),
        ],
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{
          'message',
          'traceId',
          'isRetryable',
          'code',
          'requestId',
          'partialOutput',
          'kind',
        }.contains(key)) {
          violations.add(
            FieldViolation(
              path: '/${ZorphyPatchWire.pointerToken(key)}',
              expected: 'a declared field',
              actual: 'unknown key',
              code: 'unknown_field',
            ),
          );
        }
      }
    }
    final Object? raw_message = rawMap['message'];
    final String? _message = _boundaryAs<String>(
      raw_message,
      messagePointer,
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    bool? _isRetryable;
    if (rawMap.containsKey('isRetryable')) {
      _isRetryable = _boundaryAs<bool>(
        raw_isRetryable,
        isRetryablePointer,
        violations,
      );
    }
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, codePointer, violations);
    }
    final Object? raw_requestId = rawMap['requestId'];
    String? _requestId;
    if (raw_requestId != null) {
      _requestId = _boundaryAs<String>(
        raw_requestId,
        requestIdPointer,
        violations,
      );
    }
    final Object? raw_partialOutput = rawMap['partialOutput'];
    Map<String, Object?>? _partialOutput;
    if (raw_partialOutput != null) {
      final map_partialOutput = _boundaryObject(
        raw_partialOutput,
        partialOutputPointer,
        violations,
      );
      if (map_partialOutput != null) {
        final decoded_partialOutput = <String, Object?>{};
        for (final entry in map_partialOutput.entries) {
          final path_partialOutput =
              partialOutputPointer +
              '/' +
              ZorphyPatchWire.pointerToken(entry.key);
          if (map_partialOutput[entry.key] == null) {
            decoded_partialOutput[entry.key] = null;
          } else {
            final element_partialOutput = _boundaryAs<Object?>(
              map_partialOutput[entry.key],
              path_partialOutput,
              violations,
            );
            if (element_partialOutput != null) {
              decoded_partialOutput[entry.key] = element_partialOutput;
            }
          }
        }
        _partialOutput = decoded_partialOutput;
      }
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<InterruptedFailure>(
        targetType: 'InterruptedFailure',
        violations: violations,
      );
    }
    return BoundaryOk<InterruptedFailure>(
      InterruptedFailure.fromTrusted(
        message: _message!,
        traceId: _traceId,
        isRetryable: rawMap.containsKey('isRetryable')
            ? _isRetryable!
            : _zorphyDefault_isRetryable(),
        code: _code,
        requestId: _requestId,
        partialOutput: _partialOutput,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding InterruptedFailure',
      );
    }
    final map = <String, Object?>{'kind': 'interrupted_failure'};
    map['message'] = this.message;
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
    }
    map['isRetryable'] = this.isRetryable;
    final _code = this.code;
    if (_code != null) {
      map['code'] = _code;
    }
    final _requestId = this.requestId;
    if (_requestId != null) {
      map['requestId'] = _requestId;
    }
    final _partialOutput = this.partialOutput;
    if (_partialOutput != null) {
      map['partialOutput'] = _partialOutput;
    }
    return map;
  }

  static bool _zorphyDefault_isRetryable() {
    return true;
  }

  static ZorphyBoundaryResult<InterruptedFailure> fromJson(
    Map<String, dynamic> json,
  ) {
    return InterruptedFailure.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [InterruptedFailure].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<InterruptedFailure, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      messagePointer => ZorphyLens<InterruptedFailure, Object?>(
        path: messagePointer,
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      traceIdPointer => ZorphyLens<InterruptedFailure, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      isRetryablePointer => ZorphyLens<InterruptedFailure, Object?>(
        path: isRetryablePointer,
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      codePointer => ZorphyLens<InterruptedFailure, Object?>(
        path: codePointer,
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      requestIdPointer => ZorphyLens<InterruptedFailure, Object?>(
        path: requestIdPointer,
        get: (root) => root.requestId,
        set: (root, value) => root.copyWith(requestId: value as String?),
      ),
      partialOutputPointer => ZorphyLens<InterruptedFailure, Object?>(
        path: partialOutputPointer,
        get: (root) => root.partialOutput,
        set: (root, value) =>
            root.copyWith(partialOutput: value as Map<String, Object?>?),
      ),
      _ => null,
    };
  }
}

abstract interface class InterruptedFailureCopyWith {
  InterruptedFailure call({
    String? message,
    Object? traceId = _sentinel,
    bool? isRetryable,
    Object? code = _sentinel,
    Object? requestId = _sentinel,
    Object? partialOutput = _sentinel,
  });
}

final class _InterruptedFailureCopyWith implements InterruptedFailureCopyWith {
  const _InterruptedFailureCopyWith(this._value);

  final InterruptedFailure _value;

  @override
  InterruptedFailure call({
    Object? message,
    Object? traceId = _sentinel,
    Object? isRetryable,
    Object? code = _sentinel,
    Object? requestId = _sentinel,
    Object? partialOutput = _sentinel,
  }) {
    _value;
    return InterruptedFailure.fromTrusted(
      message: message == null ? _value.message : message as String,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
      isRetryable: isRetryable == null
          ? _value.isRetryable
          : isRetryable as bool,
      code: _zorphyCopyWithIdentical(code, _sentinel)
          ? _value.code
          : code as String?,
      requestId: _zorphyCopyWithIdentical(requestId, _sentinel)
          ? _value.requestId
          : requestId as String?,
      partialOutput: _zorphyCopyWithIdentical(partialOutput, _sentinel)
          ? _value.partialOutput
          : partialOutput as Map<String, Object?>?,
    );
  }
}

class AppFailureMockData {
  AppFailureMockData._();

  static AppFailure single({int seed = 0, int depth = 0}) {
    return switch (seed % 14) {
      0 => NetworkFailureMockData.single(seed: seed, depth: depth),
      1 => RateLimitFailureMockData.single(seed: seed, depth: depth),
      2 => TimeoutFailureMockData.single(seed: seed, depth: depth),
      3 => BoundaryViolationFailureMockData.single(seed: seed, depth: depth),
      4 => CancelledFailureMockData.single(seed: seed, depth: depth),
      5 => CompositeAbortFailureMockData.single(seed: seed, depth: depth),
      6 => ConflictFailureMockData.single(seed: seed, depth: depth),
      7 => NotFoundFailureMockData.single(seed: seed, depth: depth),
      8 => PolicyDeniedFailureMockData.single(seed: seed, depth: depth),
      9 => UnauthenticatedFailureMockData.single(seed: seed, depth: depth),
      10 => StorageFailureMockData.single(seed: seed, depth: depth),
      11 => UnexpectedFailureMockData.single(seed: seed, depth: depth),
      12 => SyncCursorRejectedFailureMockData.single(seed: seed, depth: depth),
      13 => InterruptedFailureMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static AppFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<AppFailure> list({int count = 10}) {
    return List<AppFailure>.generate(count, (index) => single(seed: index));
  }
}

class AppFailureWireFixtures {
  AppFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return AppFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(
      Map<String, Object?>.of(base)..remove('kind'),
    ); // missing discriminator
    maps.add(
      Map<String, Object?>.of(base)..['kind'] = '__unknown_discriminator__',
    ); // unknown discriminator
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['statusCode'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['vendorCode'] = 12345);
    final base1 = validMap(seed: 1);
    maps.add(Map<String, Object?>.of(base1)..remove('message'));
    maps.add(Map<String, Object?>.of(base1)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base1)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base1)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base1)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base1)..['scope'] = 12345);
    final base2 = validMap(seed: 2);
    maps.add(Map<String, Object?>.of(base2)..remove('message'));
    maps.add(Map<String, Object?>.of(base2)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base2)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base2)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base2)..['code'] = 12345);
    final base3 = validMap(seed: 3);
    maps.add(Map<String, Object?>.of(base3)..remove('message'));
    maps.add(Map<String, Object?>.of(base3)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base3)..remove('violations'));
    maps.add(Map<String, Object?>.of(base3)..['violations'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base3)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base3)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base3)..['code'] = 12345);
    final base4 = validMap(seed: 4);
    maps.add(Map<String, Object?>.of(base4)..remove('message'));
    maps.add(Map<String, Object?>.of(base4)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base4)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base4)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base4)..['code'] = 12345);
    final base5 = validMap(seed: 5);
    maps.add(Map<String, Object?>.of(base5)..remove('message'));
    maps.add(Map<String, Object?>.of(base5)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base5)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base5)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base5)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base5)..remove('failures'));
    maps.add(Map<String, Object?>.of(base5)..['failures'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base5)..remove('attemptedCompensations'));
    maps.add(
      Map<String, Object?>.of(base5)..['attemptedCompensations'] = 'not-an-int',
    );
    final base6 = validMap(seed: 6);
    maps.add(Map<String, Object?>.of(base6)..remove('message'));
    maps.add(Map<String, Object?>.of(base6)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base6)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base6)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base6)..['code'] = 12345);
    final base7 = validMap(seed: 7);
    maps.add(Map<String, Object?>.of(base7)..remove('message'));
    maps.add(Map<String, Object?>.of(base7)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base7)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base7)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base7)..['code'] = 12345);
    final base8 = validMap(seed: 8);
    maps.add(Map<String, Object?>.of(base8)..remove('message'));
    maps.add(Map<String, Object?>.of(base8)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base8)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base8)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base8)..['code'] = 12345);
    final base9 = validMap(seed: 9);
    maps.add(Map<String, Object?>.of(base9)..remove('message'));
    maps.add(Map<String, Object?>.of(base9)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base9)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base9)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base9)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base9)..['provider'] = 12345);
    maps.add(Map<String, Object?>.of(base9)..['renewalHint'] = 12345);
    final base10 = validMap(seed: 10);
    maps.add(Map<String, Object?>.of(base10)..remove('message'));
    maps.add(Map<String, Object?>.of(base10)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base10)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base10)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base10)..['code'] = 12345);
    final base11 = validMap(seed: 11);
    maps.add(Map<String, Object?>.of(base11)..remove('message'));
    maps.add(Map<String, Object?>.of(base11)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base11)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base11)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base11)..['code'] = 12345);
    final base12 = validMap(seed: 12);
    maps.add(Map<String, Object?>.of(base12)..remove('message'));
    maps.add(Map<String, Object?>.of(base12)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base12)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base12)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base12)..['code'] = 12345);
    final base13 = validMap(seed: 13);
    maps.add(Map<String, Object?>.of(base13)..remove('message'));
    maps.add(Map<String, Object?>.of(base13)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base13)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base13)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base13)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base13)..['requestId'] = 12345);
    maps.add(Map<String, Object?>.of(base13)..['partialOutput'] = 'not-a-map');
    return maps;
  }
}

class NetworkFailureMockData {
  NetworkFailureMockData._();

  static NetworkFailure single({int seed = 0, int depth = 0}) {
    return NetworkFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
      statusCode: seed % 97 + 535,
      retryAfter: Duration(hours: seed + 84),
      requestUri: Uri.parse('https://example.com/${seed}'),
      reason: NetworkFailureReason
          .values[seed % NetworkFailureReason.values.length],
      vendorCode: 'vendorcode-${seed}',
    );
  }

  static NetworkFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<NetworkFailure> list({int count = 10}) {
    return List<NetworkFailure>.generate(count, (index) => single(seed: index));
  }
}

class NetworkFailureWireFixtures {
  NetworkFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return NetworkFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['statusCode'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['vendorCode'] = 12345);
    return maps;
  }
}

class RateLimitFailureMockData {
  RateLimitFailureMockData._();

  static RateLimitFailure single({int seed = 0, int depth = 0}) {
    return RateLimitFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
      retryAfter: Duration(hours: seed + 84),
      scope: 'scope-${seed}',
    );
  }

  static RateLimitFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<RateLimitFailure> list({int count = 10}) {
    return List<RateLimitFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class RateLimitFailureWireFixtures {
  RateLimitFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return RateLimitFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['scope'] = 12345);
    return maps;
  }
}

class TimeoutFailureMockData {
  TimeoutFailureMockData._();

  static TimeoutFailure single({int seed = 0, int depth = 0}) {
    return TimeoutFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static TimeoutFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<TimeoutFailure> list({int count = 10}) {
    return List<TimeoutFailure>.generate(count, (index) => single(seed: index));
  }
}

class TimeoutFailureWireFixtures {
  TimeoutFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return TimeoutFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class BoundaryViolationFailureMockData {
  BoundaryViolationFailureMockData._();

  static BoundaryViolationFailure single({int seed = 0, int depth = 0}) {
    return BoundaryViolationFailure.fromTrusted(
      message: 'message-${seed}',
      violations: [],
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static BoundaryViolationFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<BoundaryViolationFailure> list({int count = 10}) {
    return List<BoundaryViolationFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class BoundaryViolationFailureWireFixtures {
  BoundaryViolationFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return BoundaryViolationFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('violations'));
    maps.add(Map<String, Object?>.of(base)..['violations'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class CancelledFailureMockData {
  CancelledFailureMockData._();

  static CancelledFailure single({int seed = 0, int depth = 0}) {
    return CancelledFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static CancelledFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CancelledFailure> list({int count = 10}) {
    return List<CancelledFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CancelledFailureWireFixtures {
  CancelledFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CancelledFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class CompositeAbortFailureMockData {
  CompositeAbortFailureMockData._();

  static CompositeAbortFailure single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'CompositeAbortFailureMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return CompositeAbortFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
      failures: [?AppFailureMockData.maybeSingle(seed: seed, depth: depth + 1)],
      attemptedCompensations: seed % 97 + 997,
    );
  }

  static CompositeAbortFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CompositeAbortFailure> list({int count = 10}) {
    return List<CompositeAbortFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CompositeAbortFailureWireFixtures {
  CompositeAbortFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CompositeAbortFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('failures'));
    maps.add(Map<String, Object?>.of(base)..['failures'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('attemptedCompensations'));
    maps.add(
      Map<String, Object?>.of(base)..['attemptedCompensations'] = 'not-an-int',
    );
    return maps;
  }
}

class ConflictFailureMockData {
  ConflictFailureMockData._();

  static ConflictFailure single({int seed = 0, int depth = 0}) {
    return ConflictFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static ConflictFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ConflictFailure> list({int count = 10}) {
    return List<ConflictFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ConflictFailureWireFixtures {
  ConflictFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ConflictFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class NotFoundFailureMockData {
  NotFoundFailureMockData._();

  static NotFoundFailure single({int seed = 0, int depth = 0}) {
    return NotFoundFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static NotFoundFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<NotFoundFailure> list({int count = 10}) {
    return List<NotFoundFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class NotFoundFailureWireFixtures {
  NotFoundFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return NotFoundFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class PolicyDeniedFailureMockData {
  PolicyDeniedFailureMockData._();

  static PolicyDeniedFailure single({int seed = 0, int depth = 0}) {
    return PolicyDeniedFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static PolicyDeniedFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<PolicyDeniedFailure> list({int count = 10}) {
    return List<PolicyDeniedFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class PolicyDeniedFailureWireFixtures {
  PolicyDeniedFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return PolicyDeniedFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class UnauthenticatedFailureMockData {
  UnauthenticatedFailureMockData._();

  static UnauthenticatedFailure single({int seed = 0, int depth = 0}) {
    return UnauthenticatedFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
      provider: 'provider-${seed}',
      renewalHint: 'renewalhint-${seed}',
    );
  }

  static UnauthenticatedFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<UnauthenticatedFailure> list({int count = 10}) {
    return List<UnauthenticatedFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class UnauthenticatedFailureWireFixtures {
  UnauthenticatedFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return UnauthenticatedFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['provider'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['renewalHint'] = 12345);
    return maps;
  }
}

class StorageFailureMockData {
  StorageFailureMockData._();

  static StorageFailure single({int seed = 0, int depth = 0}) {
    return StorageFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static StorageFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<StorageFailure> list({int count = 10}) {
    return List<StorageFailure>.generate(count, (index) => single(seed: index));
  }
}

class StorageFailureWireFixtures {
  StorageFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return StorageFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class UnexpectedFailureMockData {
  UnexpectedFailureMockData._();

  static UnexpectedFailure single({int seed = 0, int depth = 0}) {
    return UnexpectedFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static UnexpectedFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<UnexpectedFailure> list({int count = 10}) {
    return List<UnexpectedFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class UnexpectedFailureWireFixtures {
  UnexpectedFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return UnexpectedFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class SyncCursorRejectedFailureMockData {
  SyncCursorRejectedFailureMockData._();

  static SyncCursorRejectedFailure single({int seed = 0, int depth = 0}) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static SyncCursorRejectedFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<SyncCursorRejectedFailure> list({int count = 10}) {
    return List<SyncCursorRejectedFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class SyncCursorRejectedFailureWireFixtures {
  SyncCursorRejectedFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return SyncCursorRejectedFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    return maps;
  }
}

class InterruptedFailureMockData {
  InterruptedFailureMockData._();

  static InterruptedFailure single({int seed = 0, int depth = 0}) {
    return InterruptedFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
      requestId: 'requestid-${seed}',
      partialOutput: {},
    );
  }

  static InterruptedFailure? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<InterruptedFailure> list({int count = 10}) {
    return List<InterruptedFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class InterruptedFailureWireFixtures {
  InterruptedFailureWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return InterruptedFailureMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('message'));
    maps.add(Map<String, Object?>.of(base)..['message'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['isRetryable'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['code'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['requestId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['partialOutput'] = 'not-a-map');
    return maps;
  }
}

String _boundaryDescribe(Object? value) {
  if (value == null) {
    return 'null';
  }
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

List<FieldViolation> _boundaryPrefix(
  List<FieldViolation> violations,
  String path,
) {
  return violations
      .map(
        (violation) => FieldViolation(
          path: path + violation.path,
          expected: violation.expected,
          actual: violation.actual,
          code: violation.code,
        ),
      )
      .toList();
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: '$T',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

Map<String, Object?>? _boundaryObject(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is Map<String, Object?>) {
    return value;
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'Map<String, Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

List<Object?>? _boundaryList(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is List<Object?>) {
    return value;
  }
  if (value is List) {
    return List<Object?>.of(value);
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'List<Object?>',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

Uri? _boundaryUri(Object? value, String path, List<FieldViolation> violations) {
  if (value is Uri) {
    return value;
  }
  if (value is String) {
    final parsed = Uri.tryParse(value);
    if (parsed != null) {
      return parsed;
    }
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'Uri (String)',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [NetworkFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `NetworkFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class NetworkFailureLenses {
  const NetworkFailureLenses();

  ZorphyLens<NetworkFailure, String> get message =>
      const ZorphyLens<NetworkFailure, String>(
        path: NetworkFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(NetworkFailure root) => root.message;

  static NetworkFailure _setMessage(NetworkFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<NetworkFailure, String?> get traceId =>
      const ZorphyLens<NetworkFailure, String?>(
        path: NetworkFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(NetworkFailure root) => root.traceId;

  static NetworkFailure _setTraceId(NetworkFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<NetworkFailure, bool> get isRetryable =>
      const ZorphyLens<NetworkFailure, bool>(
        path: NetworkFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(NetworkFailure root) => root.isRetryable;

  static NetworkFailure _setIsRetryable(NetworkFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<NetworkFailure, String?> get code =>
      const ZorphyLens<NetworkFailure, String?>(
        path: NetworkFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(NetworkFailure root) => root.code;

  static NetworkFailure _setCode(NetworkFailure root, String? value) =>
      root.copyWith(code: value);

  ZorphyLens<NetworkFailure, int?> get statusCode =>
      const ZorphyLens<NetworkFailure, int?>(
        path: NetworkFailure.statusCodePointer,
        get: _getStatusCode,
        set: _setStatusCode,
      );

  static int? _getStatusCode(NetworkFailure root) => root.statusCode;

  static NetworkFailure _setStatusCode(NetworkFailure root, int? value) =>
      root.copyWith(statusCode: value);

  ZorphyLens<NetworkFailure, Duration?> get retryAfter =>
      const ZorphyLens<NetworkFailure, Duration?>(
        path: NetworkFailure.retryAfterPointer,
        get: _getRetryAfter,
        set: _setRetryAfter,
      );

  static Duration? _getRetryAfter(NetworkFailure root) => root.retryAfter;

  static NetworkFailure _setRetryAfter(NetworkFailure root, Duration? value) =>
      root.copyWith(retryAfter: value);

  ZorphyLens<NetworkFailure, Uri?> get requestUri =>
      const ZorphyLens<NetworkFailure, Uri?>(
        path: NetworkFailure.requestUriPointer,
        get: _getRequestUri,
        set: _setRequestUri,
      );

  static Uri? _getRequestUri(NetworkFailure root) => root.requestUri;

  static NetworkFailure _setRequestUri(NetworkFailure root, Uri? value) =>
      root.copyWith(requestUri: value);

  ZorphyLens<NetworkFailure, NetworkFailureReason?> get reason =>
      const ZorphyLens<NetworkFailure, NetworkFailureReason?>(
        path: NetworkFailure.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static NetworkFailureReason? _getReason(NetworkFailure root) => root.reason;

  static NetworkFailure _setReason(
    NetworkFailure root,
    NetworkFailureReason? value,
  ) => root.copyWith(reason: value);

  ZorphyLens<NetworkFailure, String?> get vendorCode =>
      const ZorphyLens<NetworkFailure, String?>(
        path: NetworkFailure.vendorCodePointer,
        get: _getVendorCode,
        set: _setVendorCode,
      );

  static String? _getVendorCode(NetworkFailure root) => root.vendorCode;

  static NetworkFailure _setVendorCode(NetworkFailure root, String? value) =>
      root.copyWith(vendorCode: value);
}

/// Typed lenses over [RateLimitFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `RateLimitFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class RateLimitFailureLenses {
  const RateLimitFailureLenses();

  ZorphyLens<RateLimitFailure, String> get message =>
      const ZorphyLens<RateLimitFailure, String>(
        path: RateLimitFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(RateLimitFailure root) => root.message;

  static RateLimitFailure _setMessage(RateLimitFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<RateLimitFailure, String?> get traceId =>
      const ZorphyLens<RateLimitFailure, String?>(
        path: RateLimitFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(RateLimitFailure root) => root.traceId;

  static RateLimitFailure _setTraceId(RateLimitFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<RateLimitFailure, bool> get isRetryable =>
      const ZorphyLens<RateLimitFailure, bool>(
        path: RateLimitFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(RateLimitFailure root) => root.isRetryable;

  static RateLimitFailure _setIsRetryable(RateLimitFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<RateLimitFailure, String?> get code =>
      const ZorphyLens<RateLimitFailure, String?>(
        path: RateLimitFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(RateLimitFailure root) => root.code;

  static RateLimitFailure _setCode(RateLimitFailure root, String? value) =>
      root.copyWith(code: value);

  ZorphyLens<RateLimitFailure, Duration?> get retryAfter =>
      const ZorphyLens<RateLimitFailure, Duration?>(
        path: RateLimitFailure.retryAfterPointer,
        get: _getRetryAfter,
        set: _setRetryAfter,
      );

  static Duration? _getRetryAfter(RateLimitFailure root) => root.retryAfter;

  static RateLimitFailure _setRetryAfter(
    RateLimitFailure root,
    Duration? value,
  ) => root.copyWith(retryAfter: value);

  ZorphyLens<RateLimitFailure, String?> get scope =>
      const ZorphyLens<RateLimitFailure, String?>(
        path: RateLimitFailure.scopePointer,
        get: _getScope,
        set: _setScope,
      );

  static String? _getScope(RateLimitFailure root) => root.scope;

  static RateLimitFailure _setScope(RateLimitFailure root, String? value) =>
      root.copyWith(scope: value);
}

/// Typed lenses over [TimeoutFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `TimeoutFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class TimeoutFailureLenses {
  const TimeoutFailureLenses();

  ZorphyLens<TimeoutFailure, String> get message =>
      const ZorphyLens<TimeoutFailure, String>(
        path: TimeoutFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(TimeoutFailure root) => root.message;

  static TimeoutFailure _setMessage(TimeoutFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<TimeoutFailure, String?> get traceId =>
      const ZorphyLens<TimeoutFailure, String?>(
        path: TimeoutFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(TimeoutFailure root) => root.traceId;

  static TimeoutFailure _setTraceId(TimeoutFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<TimeoutFailure, bool> get isRetryable =>
      const ZorphyLens<TimeoutFailure, bool>(
        path: TimeoutFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(TimeoutFailure root) => root.isRetryable;

  static TimeoutFailure _setIsRetryable(TimeoutFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<TimeoutFailure, String?> get code =>
      const ZorphyLens<TimeoutFailure, String?>(
        path: TimeoutFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(TimeoutFailure root) => root.code;

  static TimeoutFailure _setCode(TimeoutFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed lenses over [BoundaryViolationFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `BoundaryViolationFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class BoundaryViolationFailureLenses {
  const BoundaryViolationFailureLenses();

  ZorphyLens<BoundaryViolationFailure, String> get message =>
      const ZorphyLens<BoundaryViolationFailure, String>(
        path: BoundaryViolationFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(BoundaryViolationFailure root) => root.message;

  static BoundaryViolationFailure _setMessage(
    BoundaryViolationFailure root,
    String value,
  ) => root.copyWith(message: value);

  ZorphyLens<BoundaryViolationFailure, List<FieldViolation>> get violations =>
      const ZorphyLens<BoundaryViolationFailure, List<FieldViolation>>(
        path: BoundaryViolationFailure.violationsPointer,
        get: _getViolations,
        set: _setViolations,
      );

  static List<FieldViolation> _getViolations(BoundaryViolationFailure root) =>
      root.violations;

  static BoundaryViolationFailure _setViolations(
    BoundaryViolationFailure root,
    List<FieldViolation> value,
  ) => root.copyWith(violations: value);

  ZorphyLens<BoundaryViolationFailure, String?> get traceId =>
      const ZorphyLens<BoundaryViolationFailure, String?>(
        path: BoundaryViolationFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(BoundaryViolationFailure root) => root.traceId;

  static BoundaryViolationFailure _setTraceId(
    BoundaryViolationFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  ZorphyLens<BoundaryViolationFailure, bool> get isRetryable =>
      const ZorphyLens<BoundaryViolationFailure, bool>(
        path: BoundaryViolationFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(BoundaryViolationFailure root) =>
      root.isRetryable;

  static BoundaryViolationFailure _setIsRetryable(
    BoundaryViolationFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  ZorphyLens<BoundaryViolationFailure, String?> get code =>
      const ZorphyLens<BoundaryViolationFailure, String?>(
        path: BoundaryViolationFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(BoundaryViolationFailure root) => root.code;

  static BoundaryViolationFailure _setCode(
    BoundaryViolationFailure root,
    String? value,
  ) => root.copyWith(code: value);
}

/// Typed lenses over [CancelledFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CancelledFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CancelledFailureLenses {
  const CancelledFailureLenses();

  ZorphyLens<CancelledFailure, String> get message =>
      const ZorphyLens<CancelledFailure, String>(
        path: CancelledFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(CancelledFailure root) => root.message;

  static CancelledFailure _setMessage(CancelledFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<CancelledFailure, String?> get traceId =>
      const ZorphyLens<CancelledFailure, String?>(
        path: CancelledFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(CancelledFailure root) => root.traceId;

  static CancelledFailure _setTraceId(CancelledFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<CancelledFailure, bool> get isRetryable =>
      const ZorphyLens<CancelledFailure, bool>(
        path: CancelledFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(CancelledFailure root) => root.isRetryable;

  static CancelledFailure _setIsRetryable(CancelledFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<CancelledFailure, String?> get code =>
      const ZorphyLens<CancelledFailure, String?>(
        path: CancelledFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(CancelledFailure root) => root.code;

  static CancelledFailure _setCode(CancelledFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed lenses over [CompositeAbortFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CompositeAbortFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CompositeAbortFailureLenses {
  const CompositeAbortFailureLenses();

  ZorphyLens<CompositeAbortFailure, String> get message =>
      const ZorphyLens<CompositeAbortFailure, String>(
        path: CompositeAbortFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(CompositeAbortFailure root) => root.message;

  static CompositeAbortFailure _setMessage(
    CompositeAbortFailure root,
    String value,
  ) => root.copyWith(message: value);

  ZorphyLens<CompositeAbortFailure, String?> get traceId =>
      const ZorphyLens<CompositeAbortFailure, String?>(
        path: CompositeAbortFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(CompositeAbortFailure root) => root.traceId;

  static CompositeAbortFailure _setTraceId(
    CompositeAbortFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  ZorphyLens<CompositeAbortFailure, bool> get isRetryable =>
      const ZorphyLens<CompositeAbortFailure, bool>(
        path: CompositeAbortFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(CompositeAbortFailure root) => root.isRetryable;

  static CompositeAbortFailure _setIsRetryable(
    CompositeAbortFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  ZorphyLens<CompositeAbortFailure, String?> get code =>
      const ZorphyLens<CompositeAbortFailure, String?>(
        path: CompositeAbortFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(CompositeAbortFailure root) => root.code;

  static CompositeAbortFailure _setCode(
    CompositeAbortFailure root,
    String? value,
  ) => root.copyWith(code: value);

  ZorphyLens<CompositeAbortFailure, List<AppFailure>> get failures =>
      const ZorphyLens<CompositeAbortFailure, List<AppFailure>>(
        path: CompositeAbortFailure.failuresPointer,
        get: _getFailures,
        set: _setFailures,
      );

  static List<AppFailure> _getFailures(CompositeAbortFailure root) =>
      root.failures;

  static CompositeAbortFailure _setFailures(
    CompositeAbortFailure root,
    List<AppFailure> value,
  ) => root.copyWith(failures: value);

  ZorphyLens<CompositeAbortFailure, int> get attemptedCompensations =>
      const ZorphyLens<CompositeAbortFailure, int>(
        path: CompositeAbortFailure.attemptedCompensationsPointer,
        get: _getAttemptedCompensations,
        set: _setAttemptedCompensations,
      );

  static int _getAttemptedCompensations(CompositeAbortFailure root) =>
      root.attemptedCompensations;

  static CompositeAbortFailure _setAttemptedCompensations(
    CompositeAbortFailure root,
    int value,
  ) => root.copyWith(attemptedCompensations: value);
}

/// Typed lenses over [ConflictFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ConflictFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ConflictFailureLenses {
  const ConflictFailureLenses();

  ZorphyLens<ConflictFailure, String> get message =>
      const ZorphyLens<ConflictFailure, String>(
        path: ConflictFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(ConflictFailure root) => root.message;

  static ConflictFailure _setMessage(ConflictFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<ConflictFailure, String?> get traceId =>
      const ZorphyLens<ConflictFailure, String?>(
        path: ConflictFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(ConflictFailure root) => root.traceId;

  static ConflictFailure _setTraceId(ConflictFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<ConflictFailure, bool> get isRetryable =>
      const ZorphyLens<ConflictFailure, bool>(
        path: ConflictFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(ConflictFailure root) => root.isRetryable;

  static ConflictFailure _setIsRetryable(ConflictFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<ConflictFailure, String?> get code =>
      const ZorphyLens<ConflictFailure, String?>(
        path: ConflictFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(ConflictFailure root) => root.code;

  static ConflictFailure _setCode(ConflictFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed lenses over [NotFoundFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `NotFoundFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class NotFoundFailureLenses {
  const NotFoundFailureLenses();

  ZorphyLens<NotFoundFailure, String> get message =>
      const ZorphyLens<NotFoundFailure, String>(
        path: NotFoundFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(NotFoundFailure root) => root.message;

  static NotFoundFailure _setMessage(NotFoundFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<NotFoundFailure, String?> get traceId =>
      const ZorphyLens<NotFoundFailure, String?>(
        path: NotFoundFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(NotFoundFailure root) => root.traceId;

  static NotFoundFailure _setTraceId(NotFoundFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<NotFoundFailure, bool> get isRetryable =>
      const ZorphyLens<NotFoundFailure, bool>(
        path: NotFoundFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(NotFoundFailure root) => root.isRetryable;

  static NotFoundFailure _setIsRetryable(NotFoundFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<NotFoundFailure, String?> get code =>
      const ZorphyLens<NotFoundFailure, String?>(
        path: NotFoundFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(NotFoundFailure root) => root.code;

  static NotFoundFailure _setCode(NotFoundFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed lenses over [PolicyDeniedFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `PolicyDeniedFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class PolicyDeniedFailureLenses {
  const PolicyDeniedFailureLenses();

  ZorphyLens<PolicyDeniedFailure, String> get message =>
      const ZorphyLens<PolicyDeniedFailure, String>(
        path: PolicyDeniedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(PolicyDeniedFailure root) => root.message;

  static PolicyDeniedFailure _setMessage(
    PolicyDeniedFailure root,
    String value,
  ) => root.copyWith(message: value);

  ZorphyLens<PolicyDeniedFailure, String?> get traceId =>
      const ZorphyLens<PolicyDeniedFailure, String?>(
        path: PolicyDeniedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(PolicyDeniedFailure root) => root.traceId;

  static PolicyDeniedFailure _setTraceId(
    PolicyDeniedFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  ZorphyLens<PolicyDeniedFailure, bool> get isRetryable =>
      const ZorphyLens<PolicyDeniedFailure, bool>(
        path: PolicyDeniedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(PolicyDeniedFailure root) => root.isRetryable;

  static PolicyDeniedFailure _setIsRetryable(
    PolicyDeniedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  ZorphyLens<PolicyDeniedFailure, String?> get code =>
      const ZorphyLens<PolicyDeniedFailure, String?>(
        path: PolicyDeniedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(PolicyDeniedFailure root) => root.code;

  static PolicyDeniedFailure _setCode(
    PolicyDeniedFailure root,
    String? value,
  ) => root.copyWith(code: value);
}

/// Typed lenses over [UnauthenticatedFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `UnauthenticatedFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class UnauthenticatedFailureLenses {
  const UnauthenticatedFailureLenses();

  ZorphyLens<UnauthenticatedFailure, String> get message =>
      const ZorphyLens<UnauthenticatedFailure, String>(
        path: UnauthenticatedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(UnauthenticatedFailure root) => root.message;

  static UnauthenticatedFailure _setMessage(
    UnauthenticatedFailure root,
    String value,
  ) => root.copyWith(message: value);

  ZorphyLens<UnauthenticatedFailure, String?> get traceId =>
      const ZorphyLens<UnauthenticatedFailure, String?>(
        path: UnauthenticatedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(UnauthenticatedFailure root) => root.traceId;

  static UnauthenticatedFailure _setTraceId(
    UnauthenticatedFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  ZorphyLens<UnauthenticatedFailure, bool> get isRetryable =>
      const ZorphyLens<UnauthenticatedFailure, bool>(
        path: UnauthenticatedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(UnauthenticatedFailure root) => root.isRetryable;

  static UnauthenticatedFailure _setIsRetryable(
    UnauthenticatedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  ZorphyLens<UnauthenticatedFailure, String?> get code =>
      const ZorphyLens<UnauthenticatedFailure, String?>(
        path: UnauthenticatedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(UnauthenticatedFailure root) => root.code;

  static UnauthenticatedFailure _setCode(
    UnauthenticatedFailure root,
    String? value,
  ) => root.copyWith(code: value);

  ZorphyLens<UnauthenticatedFailure, String?> get provider =>
      const ZorphyLens<UnauthenticatedFailure, String?>(
        path: UnauthenticatedFailure.providerPointer,
        get: _getProvider,
        set: _setProvider,
      );

  static String? _getProvider(UnauthenticatedFailure root) => root.provider;

  static UnauthenticatedFailure _setProvider(
    UnauthenticatedFailure root,
    String? value,
  ) => root.copyWith(provider: value);

  ZorphyLens<UnauthenticatedFailure, String?> get renewalHint =>
      const ZorphyLens<UnauthenticatedFailure, String?>(
        path: UnauthenticatedFailure.renewalHintPointer,
        get: _getRenewalHint,
        set: _setRenewalHint,
      );

  static String? _getRenewalHint(UnauthenticatedFailure root) =>
      root.renewalHint;

  static UnauthenticatedFailure _setRenewalHint(
    UnauthenticatedFailure root,
    String? value,
  ) => root.copyWith(renewalHint: value);
}

/// Typed lenses over [StorageFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `StorageFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class StorageFailureLenses {
  const StorageFailureLenses();

  ZorphyLens<StorageFailure, String> get message =>
      const ZorphyLens<StorageFailure, String>(
        path: StorageFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(StorageFailure root) => root.message;

  static StorageFailure _setMessage(StorageFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<StorageFailure, String?> get traceId =>
      const ZorphyLens<StorageFailure, String?>(
        path: StorageFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(StorageFailure root) => root.traceId;

  static StorageFailure _setTraceId(StorageFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<StorageFailure, bool> get isRetryable =>
      const ZorphyLens<StorageFailure, bool>(
        path: StorageFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(StorageFailure root) => root.isRetryable;

  static StorageFailure _setIsRetryable(StorageFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<StorageFailure, String?> get code =>
      const ZorphyLens<StorageFailure, String?>(
        path: StorageFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(StorageFailure root) => root.code;

  static StorageFailure _setCode(StorageFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed lenses over [UnexpectedFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `UnexpectedFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class UnexpectedFailureLenses {
  const UnexpectedFailureLenses();

  ZorphyLens<UnexpectedFailure, String> get message =>
      const ZorphyLens<UnexpectedFailure, String>(
        path: UnexpectedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(UnexpectedFailure root) => root.message;

  static UnexpectedFailure _setMessage(UnexpectedFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<UnexpectedFailure, String?> get traceId =>
      const ZorphyLens<UnexpectedFailure, String?>(
        path: UnexpectedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(UnexpectedFailure root) => root.traceId;

  static UnexpectedFailure _setTraceId(UnexpectedFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<UnexpectedFailure, bool> get isRetryable =>
      const ZorphyLens<UnexpectedFailure, bool>(
        path: UnexpectedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(UnexpectedFailure root) => root.isRetryable;

  static UnexpectedFailure _setIsRetryable(
    UnexpectedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  ZorphyLens<UnexpectedFailure, String?> get code =>
      const ZorphyLens<UnexpectedFailure, String?>(
        path: UnexpectedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(UnexpectedFailure root) => root.code;

  static UnexpectedFailure _setCode(UnexpectedFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed lenses over [SyncCursorRejectedFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `SyncCursorRejectedFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class SyncCursorRejectedFailureLenses {
  const SyncCursorRejectedFailureLenses();

  ZorphyLens<SyncCursorRejectedFailure, String> get message =>
      const ZorphyLens<SyncCursorRejectedFailure, String>(
        path: SyncCursorRejectedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(SyncCursorRejectedFailure root) => root.message;

  static SyncCursorRejectedFailure _setMessage(
    SyncCursorRejectedFailure root,
    String value,
  ) => root.copyWith(message: value);

  ZorphyLens<SyncCursorRejectedFailure, String?> get traceId =>
      const ZorphyLens<SyncCursorRejectedFailure, String?>(
        path: SyncCursorRejectedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(SyncCursorRejectedFailure root) => root.traceId;

  static SyncCursorRejectedFailure _setTraceId(
    SyncCursorRejectedFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  ZorphyLens<SyncCursorRejectedFailure, bool> get isRetryable =>
      const ZorphyLens<SyncCursorRejectedFailure, bool>(
        path: SyncCursorRejectedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(SyncCursorRejectedFailure root) =>
      root.isRetryable;

  static SyncCursorRejectedFailure _setIsRetryable(
    SyncCursorRejectedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  ZorphyLens<SyncCursorRejectedFailure, String?> get code =>
      const ZorphyLens<SyncCursorRejectedFailure, String?>(
        path: SyncCursorRejectedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(SyncCursorRejectedFailure root) => root.code;

  static SyncCursorRejectedFailure _setCode(
    SyncCursorRejectedFailure root,
    String? value,
  ) => root.copyWith(code: value);
}

/// Typed lenses over [InterruptedFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `InterruptedFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class InterruptedFailureLenses {
  const InterruptedFailureLenses();

  ZorphyLens<InterruptedFailure, String> get message =>
      const ZorphyLens<InterruptedFailure, String>(
        path: InterruptedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(InterruptedFailure root) => root.message;

  static InterruptedFailure _setMessage(
    InterruptedFailure root,
    String value,
  ) => root.copyWith(message: value);

  ZorphyLens<InterruptedFailure, String?> get traceId =>
      const ZorphyLens<InterruptedFailure, String?>(
        path: InterruptedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(InterruptedFailure root) => root.traceId;

  static InterruptedFailure _setTraceId(
    InterruptedFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  ZorphyLens<InterruptedFailure, bool> get isRetryable =>
      const ZorphyLens<InterruptedFailure, bool>(
        path: InterruptedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(InterruptedFailure root) => root.isRetryable;

  static InterruptedFailure _setIsRetryable(
    InterruptedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  ZorphyLens<InterruptedFailure, String?> get code =>
      const ZorphyLens<InterruptedFailure, String?>(
        path: InterruptedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(InterruptedFailure root) => root.code;

  static InterruptedFailure _setCode(InterruptedFailure root, String? value) =>
      root.copyWith(code: value);

  ZorphyLens<InterruptedFailure, String?> get requestId =>
      const ZorphyLens<InterruptedFailure, String?>(
        path: InterruptedFailure.requestIdPointer,
        get: _getRequestId,
        set: _setRequestId,
      );

  static String? _getRequestId(InterruptedFailure root) => root.requestId;

  static InterruptedFailure _setRequestId(
    InterruptedFailure root,
    String? value,
  ) => root.copyWith(requestId: value);

  ZorphyLens<InterruptedFailure, Map<String, Object?>?> get partialOutput =>
      const ZorphyLens<InterruptedFailure, Map<String, Object?>?>(
        path: InterruptedFailure.partialOutputPointer,
        get: _getPartialOutput,
        set: _setPartialOutput,
      );

  static Map<String, Object?>? _getPartialOutput(InterruptedFailure root) =>
      root.partialOutput;

  static InterruptedFailure _setPartialOutput(
    InterruptedFailure root,
    Map<String, Object?>? value,
  ) => root.copyWith(partialOutput: value);
}

/// Typed field descriptors over [NetworkFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `NetworkFailureFields.all`.
abstract final class NetworkFailureFields {
  static const ZorphyField<NetworkFailure, String> message =
      ZorphyField<NetworkFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: NetworkFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<NetworkFailure, String?> traceId =
      ZorphyField<NetworkFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: NetworkFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<NetworkFailure, bool> isRetryable =
      ZorphyField<NetworkFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: NetworkFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<NetworkFailure, String?> code =
      ZorphyField<NetworkFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: NetworkFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static const ZorphyField<NetworkFailure, int?> statusCode =
      ZorphyField<NetworkFailure, int?>(
        name: 'statusCode',
        jsonKey: 'statusCode',
        pointer: NetworkFailure.statusCodePointer,
        get: _getStatusCode,
        set: _setStatusCode,
      );

  static const ZorphyField<NetworkFailure, Duration?> retryAfter =
      ZorphyField<NetworkFailure, Duration?>(
        name: 'retryAfter',
        jsonKey: 'retryAfter',
        pointer: NetworkFailure.retryAfterPointer,
        get: _getRetryAfter,
        set: _setRetryAfter,
      );

  static const ZorphyField<NetworkFailure, Uri?> requestUri =
      ZorphyField<NetworkFailure, Uri?>(
        name: 'requestUri',
        jsonKey: 'requestUri',
        pointer: NetworkFailure.requestUriPointer,
        get: _getRequestUri,
        set: _setRequestUri,
      );

  static const ZorphyField<NetworkFailure, NetworkFailureReason?> reason =
      ZorphyField<NetworkFailure, NetworkFailureReason?>(
        name: 'reason',
        jsonKey: 'reason',
        pointer: NetworkFailure.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static const ZorphyField<NetworkFailure, String?> vendorCode =
      ZorphyField<NetworkFailure, String?>(
        name: 'vendorCode',
        jsonKey: 'vendorCode',
        pointer: NetworkFailure.vendorCodePointer,
        get: _getVendorCode,
        set: _setVendorCode,
      );

  static final List<ZorphyField<NetworkFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
        statusCode.asObject,
        retryAfter.asObject,
        requestUri.asObject,
        reason.asObject,
        vendorCode.asObject,
      ]);

  static String _getMessage(NetworkFailure root) => root.message;

  static NetworkFailure _setMessage(NetworkFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getTraceId(NetworkFailure root) => root.traceId;

  static NetworkFailure _setTraceId(NetworkFailure root, String? value) =>
      root.copyWith(traceId: value);

  static bool _getIsRetryable(NetworkFailure root) => root.isRetryable;

  static NetworkFailure _setIsRetryable(NetworkFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  static String? _getCode(NetworkFailure root) => root.code;

  static NetworkFailure _setCode(NetworkFailure root, String? value) =>
      root.copyWith(code: value);

  static int? _getStatusCode(NetworkFailure root) => root.statusCode;

  static NetworkFailure _setStatusCode(NetworkFailure root, int? value) =>
      root.copyWith(statusCode: value);

  static Duration? _getRetryAfter(NetworkFailure root) => root.retryAfter;

  static NetworkFailure _setRetryAfter(NetworkFailure root, Duration? value) =>
      root.copyWith(retryAfter: value);

  static Uri? _getRequestUri(NetworkFailure root) => root.requestUri;

  static NetworkFailure _setRequestUri(NetworkFailure root, Uri? value) =>
      root.copyWith(requestUri: value);

  static NetworkFailureReason? _getReason(NetworkFailure root) => root.reason;

  static NetworkFailure _setReason(
    NetworkFailure root,
    NetworkFailureReason? value,
  ) => root.copyWith(reason: value);

  static String? _getVendorCode(NetworkFailure root) => root.vendorCode;

  static NetworkFailure _setVendorCode(NetworkFailure root, String? value) =>
      root.copyWith(vendorCode: value);
}

/// Typed field descriptors over [RateLimitFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `RateLimitFailureFields.all`.
abstract final class RateLimitFailureFields {
  static const ZorphyField<RateLimitFailure, String> message =
      ZorphyField<RateLimitFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: RateLimitFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<RateLimitFailure, String?> traceId =
      ZorphyField<RateLimitFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: RateLimitFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<RateLimitFailure, bool> isRetryable =
      ZorphyField<RateLimitFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: RateLimitFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<RateLimitFailure, String?> code =
      ZorphyField<RateLimitFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: RateLimitFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static const ZorphyField<RateLimitFailure, Duration?> retryAfter =
      ZorphyField<RateLimitFailure, Duration?>(
        name: 'retryAfter',
        jsonKey: 'retryAfter',
        pointer: RateLimitFailure.retryAfterPointer,
        get: _getRetryAfter,
        set: _setRetryAfter,
      );

  static const ZorphyField<RateLimitFailure, String?> scope =
      ZorphyField<RateLimitFailure, String?>(
        name: 'scope',
        jsonKey: 'scope',
        pointer: RateLimitFailure.scopePointer,
        get: _getScope,
        set: _setScope,
      );

  static final List<ZorphyField<RateLimitFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
        retryAfter.asObject,
        scope.asObject,
      ]);

  static String _getMessage(RateLimitFailure root) => root.message;

  static RateLimitFailure _setMessage(RateLimitFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getTraceId(RateLimitFailure root) => root.traceId;

  static RateLimitFailure _setTraceId(RateLimitFailure root, String? value) =>
      root.copyWith(traceId: value);

  static bool _getIsRetryable(RateLimitFailure root) => root.isRetryable;

  static RateLimitFailure _setIsRetryable(RateLimitFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  static String? _getCode(RateLimitFailure root) => root.code;

  static RateLimitFailure _setCode(RateLimitFailure root, String? value) =>
      root.copyWith(code: value);

  static Duration? _getRetryAfter(RateLimitFailure root) => root.retryAfter;

  static RateLimitFailure _setRetryAfter(
    RateLimitFailure root,
    Duration? value,
  ) => root.copyWith(retryAfter: value);

  static String? _getScope(RateLimitFailure root) => root.scope;

  static RateLimitFailure _setScope(RateLimitFailure root, String? value) =>
      root.copyWith(scope: value);
}

/// Typed field descriptors over [TimeoutFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `TimeoutFailureFields.all`.
abstract final class TimeoutFailureFields {
  static const ZorphyField<TimeoutFailure, String> message =
      ZorphyField<TimeoutFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: TimeoutFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<TimeoutFailure, String?> traceId =
      ZorphyField<TimeoutFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: TimeoutFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<TimeoutFailure, bool> isRetryable =
      ZorphyField<TimeoutFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: TimeoutFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<TimeoutFailure, String?> code =
      ZorphyField<TimeoutFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: TimeoutFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<TimeoutFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(TimeoutFailure root) => root.message;

  static TimeoutFailure _setMessage(TimeoutFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getTraceId(TimeoutFailure root) => root.traceId;

  static TimeoutFailure _setTraceId(TimeoutFailure root, String? value) =>
      root.copyWith(traceId: value);

  static bool _getIsRetryable(TimeoutFailure root) => root.isRetryable;

  static TimeoutFailure _setIsRetryable(TimeoutFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  static String? _getCode(TimeoutFailure root) => root.code;

  static TimeoutFailure _setCode(TimeoutFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed field descriptors over [BoundaryViolationFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `BoundaryViolationFailureFields.all`.
abstract final class BoundaryViolationFailureFields {
  static const ZorphyField<BoundaryViolationFailure, String> message =
      ZorphyField<BoundaryViolationFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: BoundaryViolationFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<BoundaryViolationFailure, List<FieldViolation>>
  violations = ZorphyField<BoundaryViolationFailure, List<FieldViolation>>(
    name: 'violations',
    jsonKey: 'violations',
    pointer: BoundaryViolationFailure.violationsPointer,
    get: _getViolations,
    set: _setViolations,
  );

  static const ZorphyField<BoundaryViolationFailure, String?> traceId =
      ZorphyField<BoundaryViolationFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: BoundaryViolationFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<BoundaryViolationFailure, bool> isRetryable =
      ZorphyField<BoundaryViolationFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: BoundaryViolationFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<BoundaryViolationFailure, String?> code =
      ZorphyField<BoundaryViolationFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: BoundaryViolationFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<BoundaryViolationFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        violations.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(BoundaryViolationFailure root) => root.message;

  static BoundaryViolationFailure _setMessage(
    BoundaryViolationFailure root,
    String value,
  ) => root.copyWith(message: value);

  static List<FieldViolation> _getViolations(BoundaryViolationFailure root) =>
      root.violations;

  static BoundaryViolationFailure _setViolations(
    BoundaryViolationFailure root,
    List<FieldViolation> value,
  ) => root.copyWith(violations: value);

  static String? _getTraceId(BoundaryViolationFailure root) => root.traceId;

  static BoundaryViolationFailure _setTraceId(
    BoundaryViolationFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  static bool _getIsRetryable(BoundaryViolationFailure root) =>
      root.isRetryable;

  static BoundaryViolationFailure _setIsRetryable(
    BoundaryViolationFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  static String? _getCode(BoundaryViolationFailure root) => root.code;

  static BoundaryViolationFailure _setCode(
    BoundaryViolationFailure root,
    String? value,
  ) => root.copyWith(code: value);
}

/// Typed field descriptors over [CancelledFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `CancelledFailureFields.all`.
abstract final class CancelledFailureFields {
  static const ZorphyField<CancelledFailure, String> message =
      ZorphyField<CancelledFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: CancelledFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<CancelledFailure, String?> traceId =
      ZorphyField<CancelledFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: CancelledFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<CancelledFailure, bool> isRetryable =
      ZorphyField<CancelledFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: CancelledFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<CancelledFailure, String?> code =
      ZorphyField<CancelledFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: CancelledFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<CancelledFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(CancelledFailure root) => root.message;

  static CancelledFailure _setMessage(CancelledFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getTraceId(CancelledFailure root) => root.traceId;

  static CancelledFailure _setTraceId(CancelledFailure root, String? value) =>
      root.copyWith(traceId: value);

  static bool _getIsRetryable(CancelledFailure root) => root.isRetryable;

  static CancelledFailure _setIsRetryable(CancelledFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  static String? _getCode(CancelledFailure root) => root.code;

  static CancelledFailure _setCode(CancelledFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed field descriptors over [CompositeAbortFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `CompositeAbortFailureFields.all`.
abstract final class CompositeAbortFailureFields {
  static const ZorphyField<CompositeAbortFailure, String> message =
      ZorphyField<CompositeAbortFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: CompositeAbortFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<CompositeAbortFailure, String?> traceId =
      ZorphyField<CompositeAbortFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: CompositeAbortFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<CompositeAbortFailure, bool> isRetryable =
      ZorphyField<CompositeAbortFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: CompositeAbortFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<CompositeAbortFailure, String?> code =
      ZorphyField<CompositeAbortFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: CompositeAbortFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static const ZorphyField<CompositeAbortFailure, List<AppFailure>> failures =
      ZorphyField<CompositeAbortFailure, List<AppFailure>>(
        name: 'failures',
        jsonKey: 'failures',
        pointer: CompositeAbortFailure.failuresPointer,
        get: _getFailures,
        set: _setFailures,
      );

  static const ZorphyField<CompositeAbortFailure, int> attemptedCompensations =
      ZorphyField<CompositeAbortFailure, int>(
        name: 'attemptedCompensations',
        jsonKey: 'attemptedCompensations',
        pointer: CompositeAbortFailure.attemptedCompensationsPointer,
        get: _getAttemptedCompensations,
        set: _setAttemptedCompensations,
      );

  static final List<ZorphyField<CompositeAbortFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
        failures.asObject,
        attemptedCompensations.asObject,
      ]);

  static String _getMessage(CompositeAbortFailure root) => root.message;

  static CompositeAbortFailure _setMessage(
    CompositeAbortFailure root,
    String value,
  ) => root.copyWith(message: value);

  static String? _getTraceId(CompositeAbortFailure root) => root.traceId;

  static CompositeAbortFailure _setTraceId(
    CompositeAbortFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  static bool _getIsRetryable(CompositeAbortFailure root) => root.isRetryable;

  static CompositeAbortFailure _setIsRetryable(
    CompositeAbortFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  static String? _getCode(CompositeAbortFailure root) => root.code;

  static CompositeAbortFailure _setCode(
    CompositeAbortFailure root,
    String? value,
  ) => root.copyWith(code: value);

  static List<AppFailure> _getFailures(CompositeAbortFailure root) =>
      root.failures;

  static CompositeAbortFailure _setFailures(
    CompositeAbortFailure root,
    List<AppFailure> value,
  ) => root.copyWith(failures: value);

  static int _getAttemptedCompensations(CompositeAbortFailure root) =>
      root.attemptedCompensations;

  static CompositeAbortFailure _setAttemptedCompensations(
    CompositeAbortFailure root,
    int value,
  ) => root.copyWith(attemptedCompensations: value);
}

/// Typed field descriptors over [ConflictFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ConflictFailureFields.all`.
abstract final class ConflictFailureFields {
  static const ZorphyField<ConflictFailure, String> message =
      ZorphyField<ConflictFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: ConflictFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<ConflictFailure, String?> traceId =
      ZorphyField<ConflictFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: ConflictFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<ConflictFailure, bool> isRetryable =
      ZorphyField<ConflictFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: ConflictFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<ConflictFailure, String?> code =
      ZorphyField<ConflictFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: ConflictFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<ConflictFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(ConflictFailure root) => root.message;

  static ConflictFailure _setMessage(ConflictFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getTraceId(ConflictFailure root) => root.traceId;

  static ConflictFailure _setTraceId(ConflictFailure root, String? value) =>
      root.copyWith(traceId: value);

  static bool _getIsRetryable(ConflictFailure root) => root.isRetryable;

  static ConflictFailure _setIsRetryable(ConflictFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  static String? _getCode(ConflictFailure root) => root.code;

  static ConflictFailure _setCode(ConflictFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed field descriptors over [NotFoundFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `NotFoundFailureFields.all`.
abstract final class NotFoundFailureFields {
  static const ZorphyField<NotFoundFailure, String> message =
      ZorphyField<NotFoundFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: NotFoundFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<NotFoundFailure, String?> traceId =
      ZorphyField<NotFoundFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: NotFoundFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<NotFoundFailure, bool> isRetryable =
      ZorphyField<NotFoundFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: NotFoundFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<NotFoundFailure, String?> code =
      ZorphyField<NotFoundFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: NotFoundFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<NotFoundFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(NotFoundFailure root) => root.message;

  static NotFoundFailure _setMessage(NotFoundFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getTraceId(NotFoundFailure root) => root.traceId;

  static NotFoundFailure _setTraceId(NotFoundFailure root, String? value) =>
      root.copyWith(traceId: value);

  static bool _getIsRetryable(NotFoundFailure root) => root.isRetryable;

  static NotFoundFailure _setIsRetryable(NotFoundFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  static String? _getCode(NotFoundFailure root) => root.code;

  static NotFoundFailure _setCode(NotFoundFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed field descriptors over [PolicyDeniedFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `PolicyDeniedFailureFields.all`.
abstract final class PolicyDeniedFailureFields {
  static const ZorphyField<PolicyDeniedFailure, String> message =
      ZorphyField<PolicyDeniedFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: PolicyDeniedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<PolicyDeniedFailure, String?> traceId =
      ZorphyField<PolicyDeniedFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: PolicyDeniedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<PolicyDeniedFailure, bool> isRetryable =
      ZorphyField<PolicyDeniedFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: PolicyDeniedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<PolicyDeniedFailure, String?> code =
      ZorphyField<PolicyDeniedFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: PolicyDeniedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<PolicyDeniedFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(PolicyDeniedFailure root) => root.message;

  static PolicyDeniedFailure _setMessage(
    PolicyDeniedFailure root,
    String value,
  ) => root.copyWith(message: value);

  static String? _getTraceId(PolicyDeniedFailure root) => root.traceId;

  static PolicyDeniedFailure _setTraceId(
    PolicyDeniedFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  static bool _getIsRetryable(PolicyDeniedFailure root) => root.isRetryable;

  static PolicyDeniedFailure _setIsRetryable(
    PolicyDeniedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  static String? _getCode(PolicyDeniedFailure root) => root.code;

  static PolicyDeniedFailure _setCode(
    PolicyDeniedFailure root,
    String? value,
  ) => root.copyWith(code: value);
}

/// Typed field descriptors over [UnauthenticatedFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `UnauthenticatedFailureFields.all`.
abstract final class UnauthenticatedFailureFields {
  static const ZorphyField<UnauthenticatedFailure, String> message =
      ZorphyField<UnauthenticatedFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: UnauthenticatedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<UnauthenticatedFailure, String?> traceId =
      ZorphyField<UnauthenticatedFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: UnauthenticatedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<UnauthenticatedFailure, bool> isRetryable =
      ZorphyField<UnauthenticatedFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: UnauthenticatedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<UnauthenticatedFailure, String?> code =
      ZorphyField<UnauthenticatedFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: UnauthenticatedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static const ZorphyField<UnauthenticatedFailure, String?> provider =
      ZorphyField<UnauthenticatedFailure, String?>(
        name: 'provider',
        jsonKey: 'provider',
        pointer: UnauthenticatedFailure.providerPointer,
        get: _getProvider,
        set: _setProvider,
      );

  static const ZorphyField<UnauthenticatedFailure, String?> renewalHint =
      ZorphyField<UnauthenticatedFailure, String?>(
        name: 'renewalHint',
        jsonKey: 'renewalHint',
        pointer: UnauthenticatedFailure.renewalHintPointer,
        get: _getRenewalHint,
        set: _setRenewalHint,
      );

  static final List<ZorphyField<UnauthenticatedFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
        provider.asObject,
        renewalHint.asObject,
      ]);

  static String _getMessage(UnauthenticatedFailure root) => root.message;

  static UnauthenticatedFailure _setMessage(
    UnauthenticatedFailure root,
    String value,
  ) => root.copyWith(message: value);

  static String? _getTraceId(UnauthenticatedFailure root) => root.traceId;

  static UnauthenticatedFailure _setTraceId(
    UnauthenticatedFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  static bool _getIsRetryable(UnauthenticatedFailure root) => root.isRetryable;

  static UnauthenticatedFailure _setIsRetryable(
    UnauthenticatedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  static String? _getCode(UnauthenticatedFailure root) => root.code;

  static UnauthenticatedFailure _setCode(
    UnauthenticatedFailure root,
    String? value,
  ) => root.copyWith(code: value);

  static String? _getProvider(UnauthenticatedFailure root) => root.provider;

  static UnauthenticatedFailure _setProvider(
    UnauthenticatedFailure root,
    String? value,
  ) => root.copyWith(provider: value);

  static String? _getRenewalHint(UnauthenticatedFailure root) =>
      root.renewalHint;

  static UnauthenticatedFailure _setRenewalHint(
    UnauthenticatedFailure root,
    String? value,
  ) => root.copyWith(renewalHint: value);
}

/// Typed field descriptors over [StorageFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `StorageFailureFields.all`.
abstract final class StorageFailureFields {
  static const ZorphyField<StorageFailure, String> message =
      ZorphyField<StorageFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: StorageFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<StorageFailure, String?> traceId =
      ZorphyField<StorageFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: StorageFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<StorageFailure, bool> isRetryable =
      ZorphyField<StorageFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: StorageFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<StorageFailure, String?> code =
      ZorphyField<StorageFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: StorageFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<StorageFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(StorageFailure root) => root.message;

  static StorageFailure _setMessage(StorageFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getTraceId(StorageFailure root) => root.traceId;

  static StorageFailure _setTraceId(StorageFailure root, String? value) =>
      root.copyWith(traceId: value);

  static bool _getIsRetryable(StorageFailure root) => root.isRetryable;

  static StorageFailure _setIsRetryable(StorageFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  static String? _getCode(StorageFailure root) => root.code;

  static StorageFailure _setCode(StorageFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed field descriptors over [UnexpectedFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `UnexpectedFailureFields.all`.
abstract final class UnexpectedFailureFields {
  static const ZorphyField<UnexpectedFailure, String> message =
      ZorphyField<UnexpectedFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: UnexpectedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<UnexpectedFailure, String?> traceId =
      ZorphyField<UnexpectedFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: UnexpectedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<UnexpectedFailure, bool> isRetryable =
      ZorphyField<UnexpectedFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: UnexpectedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<UnexpectedFailure, String?> code =
      ZorphyField<UnexpectedFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: UnexpectedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<UnexpectedFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(UnexpectedFailure root) => root.message;

  static UnexpectedFailure _setMessage(UnexpectedFailure root, String value) =>
      root.copyWith(message: value);

  static String? _getTraceId(UnexpectedFailure root) => root.traceId;

  static UnexpectedFailure _setTraceId(UnexpectedFailure root, String? value) =>
      root.copyWith(traceId: value);

  static bool _getIsRetryable(UnexpectedFailure root) => root.isRetryable;

  static UnexpectedFailure _setIsRetryable(
    UnexpectedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  static String? _getCode(UnexpectedFailure root) => root.code;

  static UnexpectedFailure _setCode(UnexpectedFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed field descriptors over [SyncCursorRejectedFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `SyncCursorRejectedFailureFields.all`.
abstract final class SyncCursorRejectedFailureFields {
  static const ZorphyField<SyncCursorRejectedFailure, String> message =
      ZorphyField<SyncCursorRejectedFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: SyncCursorRejectedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<SyncCursorRejectedFailure, String?> traceId =
      ZorphyField<SyncCursorRejectedFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: SyncCursorRejectedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<SyncCursorRejectedFailure, bool> isRetryable =
      ZorphyField<SyncCursorRejectedFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: SyncCursorRejectedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<SyncCursorRejectedFailure, String?> code =
      ZorphyField<SyncCursorRejectedFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: SyncCursorRejectedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<SyncCursorRejectedFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
      ]);

  static String _getMessage(SyncCursorRejectedFailure root) => root.message;

  static SyncCursorRejectedFailure _setMessage(
    SyncCursorRejectedFailure root,
    String value,
  ) => root.copyWith(message: value);

  static String? _getTraceId(SyncCursorRejectedFailure root) => root.traceId;

  static SyncCursorRejectedFailure _setTraceId(
    SyncCursorRejectedFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  static bool _getIsRetryable(SyncCursorRejectedFailure root) =>
      root.isRetryable;

  static SyncCursorRejectedFailure _setIsRetryable(
    SyncCursorRejectedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  static String? _getCode(SyncCursorRejectedFailure root) => root.code;

  static SyncCursorRejectedFailure _setCode(
    SyncCursorRejectedFailure root,
    String? value,
  ) => root.copyWith(code: value);
}

/// Typed field descriptors over [InterruptedFailure] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `InterruptedFailureFields.all`.
abstract final class InterruptedFailureFields {
  static const ZorphyField<InterruptedFailure, String> message =
      ZorphyField<InterruptedFailure, String>(
        name: 'message',
        jsonKey: 'message',
        pointer: InterruptedFailure.messagePointer,
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<InterruptedFailure, String?> traceId =
      ZorphyField<InterruptedFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: InterruptedFailure.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<InterruptedFailure, bool> isRetryable =
      ZorphyField<InterruptedFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: InterruptedFailure.isRetryablePointer,
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<InterruptedFailure, String?> code =
      ZorphyField<InterruptedFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: InterruptedFailure.codePointer,
        get: _getCode,
        set: _setCode,
      );

  static const ZorphyField<InterruptedFailure, String?> requestId =
      ZorphyField<InterruptedFailure, String?>(
        name: 'requestId',
        jsonKey: 'requestId',
        pointer: InterruptedFailure.requestIdPointer,
        get: _getRequestId,
        set: _setRequestId,
      );

  static const ZorphyField<InterruptedFailure, Map<String, Object?>?>
  partialOutput = ZorphyField<InterruptedFailure, Map<String, Object?>?>(
    name: 'partialOutput',
    jsonKey: 'partialOutput',
    pointer: InterruptedFailure.partialOutputPointer,
    get: _getPartialOutput,
    set: _setPartialOutput,
  );

  static final List<ZorphyField<InterruptedFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
        requestId.asObject,
        partialOutput.asObject,
      ]);

  static String _getMessage(InterruptedFailure root) => root.message;

  static InterruptedFailure _setMessage(
    InterruptedFailure root,
    String value,
  ) => root.copyWith(message: value);

  static String? _getTraceId(InterruptedFailure root) => root.traceId;

  static InterruptedFailure _setTraceId(
    InterruptedFailure root,
    String? value,
  ) => root.copyWith(traceId: value);

  static bool _getIsRetryable(InterruptedFailure root) => root.isRetryable;

  static InterruptedFailure _setIsRetryable(
    InterruptedFailure root,
    bool value,
  ) => root.copyWith(isRetryable: value);

  static String? _getCode(InterruptedFailure root) => root.code;

  static InterruptedFailure _setCode(InterruptedFailure root, String? value) =>
      root.copyWith(code: value);

  static String? _getRequestId(InterruptedFailure root) => root.requestId;

  static InterruptedFailure _setRequestId(
    InterruptedFailure root,
    String? value,
  ) => root.copyWith(requestId: value);

  static Map<String, Object?>? _getPartialOutput(InterruptedFailure root) =>
      root.partialOutput;

  static InterruptedFailure _setPartialOutput(
    InterruptedFailure root,
    Map<String, Object?>? value,
  ) => root.copyWith(partialOutput: value);
}

/// The reflection-free value descriptor for [NetworkFailure] (arrrrny/zorphy#1167).
final class _NetworkFailureDescriptor
    implements ZorphyValueDescriptor<NetworkFailure> {
  const _NetworkFailureDescriptor._();

  static final List<ZorphyDescriptorField<NetworkFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'statusCode',
      (entity) => entity.statusCode,
      (entity, value) => entity.copyWith(statusCode: value as int?),
    )),
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'retryAfter',
      (entity) => entity.retryAfter,
      (entity, value) => entity.copyWith(retryAfter: value as Duration?),
    )),
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'requestUri',
      (entity) => entity.requestUri,
      (entity, value) => entity.copyWith(requestUri: value as Uri?),
    )),
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'reason',
      (entity) => entity.reason,
      (entity, value) =>
          entity.copyWith(reason: value as NetworkFailureReason?),
    )),
    (ZorphyDescriptorField<NetworkFailure, Object?>(
      'vendorCode',
      (entity) => entity.vendorCode,
      (entity, value) => entity.copyWith(vendorCode: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    NetworkFailure.messagePointer,
    NetworkFailure.traceIdPointer,
    NetworkFailure.isRetryablePointer,
    NetworkFailure.codePointer,
    NetworkFailure.statusCodePointer,
    NetworkFailure.retryAfterPointer,
    NetworkFailure.requestUriPointer,
    NetworkFailure.reasonPointer,
    NetworkFailure.vendorCodePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    NetworkFailure.messagePointer,
    NetworkFailure.traceIdPointer,
    NetworkFailure.isRetryablePointer,
    NetworkFailure.codePointer,
    NetworkFailure.statusCodePointer,
    NetworkFailure.retryAfterPointer,
    NetworkFailure.requestUriPointer,
    NetworkFailure.reasonPointer,
    NetworkFailure.vendorCodePointer,
  ];

  String get typeName {
    return 'NetworkFailure';
  }

  List<ZorphyDescriptorField<NetworkFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'statusCode',
        (entity) => entity.statusCode,
        (entity, value) => entity.copyWith(statusCode: value as int?),
      ),
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'retryAfter',
        (entity) => entity.retryAfter,
        (entity, value) => entity.copyWith(retryAfter: value as Duration?),
      ),
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'requestUri',
        (entity) => entity.requestUri,
        (entity, value) => entity.copyWith(requestUri: value as Uri?),
      ),
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'reason',
        (entity) => entity.reason,
        (entity, value) =>
            entity.copyWith(reason: value as NetworkFailureReason?),
      ),
      ZorphyDescriptorField<NetworkFailure, Object?>(
        'vendorCode',
        (entity) => entity.vendorCode,
        (entity, value) => entity.copyWith(vendorCode: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(NetworkFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<NetworkFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return NetworkFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<NetworkFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<NetworkFailure, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [RateLimitFailure] (arrrrny/zorphy#1167).
final class _RateLimitFailureDescriptor
    implements ZorphyValueDescriptor<RateLimitFailure> {
  const _RateLimitFailureDescriptor._();

  static final List<ZorphyDescriptorField<RateLimitFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<RateLimitFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<RateLimitFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<RateLimitFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<RateLimitFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
    (ZorphyDescriptorField<RateLimitFailure, Object?>(
      'retryAfter',
      (entity) => entity.retryAfter,
      (entity, value) => entity.copyWith(retryAfter: value as Duration?),
    )),
    (ZorphyDescriptorField<RateLimitFailure, Object?>(
      'scope',
      (entity) => entity.scope,
      (entity, value) => entity.copyWith(scope: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    RateLimitFailure.messagePointer,
    RateLimitFailure.traceIdPointer,
    RateLimitFailure.isRetryablePointer,
    RateLimitFailure.codePointer,
    RateLimitFailure.retryAfterPointer,
    RateLimitFailure.scopePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    RateLimitFailure.messagePointer,
    RateLimitFailure.traceIdPointer,
    RateLimitFailure.isRetryablePointer,
    RateLimitFailure.codePointer,
    RateLimitFailure.retryAfterPointer,
    RateLimitFailure.scopePointer,
  ];

  String get typeName {
    return 'RateLimitFailure';
  }

  List<ZorphyDescriptorField<RateLimitFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<RateLimitFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<RateLimitFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<RateLimitFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<RateLimitFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
      ZorphyDescriptorField<RateLimitFailure, Object?>(
        'retryAfter',
        (entity) => entity.retryAfter,
        (entity, value) => entity.copyWith(retryAfter: value as Duration?),
      ),
      ZorphyDescriptorField<RateLimitFailure, Object?>(
        'scope',
        (entity) => entity.scope,
        (entity, value) => entity.copyWith(scope: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(RateLimitFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<RateLimitFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return RateLimitFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<RateLimitFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<RateLimitFailure, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [TimeoutFailure] (arrrrny/zorphy#1167).
final class _TimeoutFailureDescriptor
    implements ZorphyValueDescriptor<TimeoutFailure> {
  const _TimeoutFailureDescriptor._();

  static final List<ZorphyDescriptorField<TimeoutFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<TimeoutFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<TimeoutFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<TimeoutFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<TimeoutFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    TimeoutFailure.messagePointer,
    TimeoutFailure.traceIdPointer,
    TimeoutFailure.isRetryablePointer,
    TimeoutFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    TimeoutFailure.messagePointer,
    TimeoutFailure.traceIdPointer,
    TimeoutFailure.isRetryablePointer,
    TimeoutFailure.codePointer,
  ];

  String get typeName {
    return 'TimeoutFailure';
  }

  List<ZorphyDescriptorField<TimeoutFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<TimeoutFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<TimeoutFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<TimeoutFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<TimeoutFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(TimeoutFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<TimeoutFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return TimeoutFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<TimeoutFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<TimeoutFailure, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [BoundaryViolationFailure] (arrrrny/zorphy#1167).
final class _BoundaryViolationFailureDescriptor
    implements ZorphyValueDescriptor<BoundaryViolationFailure> {
  const _BoundaryViolationFailureDescriptor._();

  static final List<ZorphyDescriptorField<BoundaryViolationFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
      'violations',
      (entity) => entity.violations,
      (entity, value) =>
          entity.copyWith(violations: value as List<FieldViolation>),
    )),
    (ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    BoundaryViolationFailure.messagePointer,
    BoundaryViolationFailure.violationsPointer,
    BoundaryViolationFailure.traceIdPointer,
    BoundaryViolationFailure.isRetryablePointer,
    BoundaryViolationFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    BoundaryViolationFailure.messagePointer,
    BoundaryViolationFailure.violationsPointer,
    BoundaryViolationFailure.traceIdPointer,
    BoundaryViolationFailure.isRetryablePointer,
    BoundaryViolationFailure.codePointer,
  ];

  String get typeName {
    return 'BoundaryViolationFailure';
  }

  List<ZorphyDescriptorField<BoundaryViolationFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
        'violations',
        (entity) => entity.violations,
        (entity, value) =>
            entity.copyWith(violations: value as List<FieldViolation>),
      ),
      ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<BoundaryViolationFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(BoundaryViolationFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<BoundaryViolationFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return BoundaryViolationFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<BoundaryViolationFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<BoundaryViolationFailure, Object?>?
  _descriptorByPointer(String pointer) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [CancelledFailure] (arrrrny/zorphy#1167).
final class _CancelledFailureDescriptor
    implements ZorphyValueDescriptor<CancelledFailure> {
  const _CancelledFailureDescriptor._();

  static final List<ZorphyDescriptorField<CancelledFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<CancelledFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<CancelledFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<CancelledFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<CancelledFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    CancelledFailure.messagePointer,
    CancelledFailure.traceIdPointer,
    CancelledFailure.isRetryablePointer,
    CancelledFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    CancelledFailure.messagePointer,
    CancelledFailure.traceIdPointer,
    CancelledFailure.isRetryablePointer,
    CancelledFailure.codePointer,
  ];

  String get typeName {
    return 'CancelledFailure';
  }

  List<ZorphyDescriptorField<CancelledFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<CancelledFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<CancelledFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<CancelledFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<CancelledFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(CancelledFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CancelledFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CancelledFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CancelledFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CancelledFailure, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [CompositeAbortFailure] (arrrrny/zorphy#1167).
final class _CompositeAbortFailureDescriptor
    implements ZorphyValueDescriptor<CompositeAbortFailure> {
  const _CompositeAbortFailureDescriptor._();

  static final List<ZorphyDescriptorField<CompositeAbortFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<CompositeAbortFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<CompositeAbortFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<CompositeAbortFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<CompositeAbortFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
    (ZorphyDescriptorField<CompositeAbortFailure, Object?>(
      'failures',
      (entity) => entity.failures,
      (entity, value) => entity.copyWith(failures: value as List<AppFailure>),
    )),
    (ZorphyDescriptorField<CompositeAbortFailure, Object?>(
      'attemptedCompensations',
      (entity) => entity.attemptedCompensations,
      (entity, value) => entity.copyWith(attemptedCompensations: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    CompositeAbortFailure.messagePointer,
    CompositeAbortFailure.traceIdPointer,
    CompositeAbortFailure.isRetryablePointer,
    CompositeAbortFailure.codePointer,
    CompositeAbortFailure.failuresPointer,
    CompositeAbortFailure.attemptedCompensationsPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    CompositeAbortFailure.messagePointer,
    CompositeAbortFailure.traceIdPointer,
    CompositeAbortFailure.isRetryablePointer,
    CompositeAbortFailure.codePointer,
    CompositeAbortFailure.failuresPointer,
    CompositeAbortFailure.attemptedCompensationsPointer,
  ];

  String get typeName {
    return 'CompositeAbortFailure';
  }

  List<ZorphyDescriptorField<CompositeAbortFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<CompositeAbortFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<CompositeAbortFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<CompositeAbortFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<CompositeAbortFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
      ZorphyDescriptorField<CompositeAbortFailure, Object?>(
        'failures',
        (entity) => entity.failures,
        (entity, value) => entity.copyWith(failures: value as List<AppFailure>),
      ),
      ZorphyDescriptorField<CompositeAbortFailure, Object?>(
        'attemptedCompensations',
        (entity) => entity.attemptedCompensations,
        (entity, value) =>
            entity.copyWith(attemptedCompensations: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(CompositeAbortFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CompositeAbortFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CompositeAbortFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CompositeAbortFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CompositeAbortFailure, Object?>?
  _descriptorByPointer(String pointer) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [ConflictFailure] (arrrrny/zorphy#1167).
final class _ConflictFailureDescriptor
    implements ZorphyValueDescriptor<ConflictFailure> {
  const _ConflictFailureDescriptor._();

  static final List<ZorphyDescriptorField<ConflictFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ConflictFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<ConflictFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<ConflictFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<ConflictFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ConflictFailure.messagePointer,
    ConflictFailure.traceIdPointer,
    ConflictFailure.isRetryablePointer,
    ConflictFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ConflictFailure.messagePointer,
    ConflictFailure.traceIdPointer,
    ConflictFailure.isRetryablePointer,
    ConflictFailure.codePointer,
  ];

  String get typeName {
    return 'ConflictFailure';
  }

  List<ZorphyDescriptorField<ConflictFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<ConflictFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<ConflictFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<ConflictFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<ConflictFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(ConflictFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ConflictFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ConflictFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ConflictFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ConflictFailure, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [NotFoundFailure] (arrrrny/zorphy#1167).
final class _NotFoundFailureDescriptor
    implements ZorphyValueDescriptor<NotFoundFailure> {
  const _NotFoundFailureDescriptor._();

  static final List<ZorphyDescriptorField<NotFoundFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<NotFoundFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<NotFoundFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<NotFoundFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<NotFoundFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    NotFoundFailure.messagePointer,
    NotFoundFailure.traceIdPointer,
    NotFoundFailure.isRetryablePointer,
    NotFoundFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    NotFoundFailure.messagePointer,
    NotFoundFailure.traceIdPointer,
    NotFoundFailure.isRetryablePointer,
    NotFoundFailure.codePointer,
  ];

  String get typeName {
    return 'NotFoundFailure';
  }

  List<ZorphyDescriptorField<NotFoundFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<NotFoundFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<NotFoundFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<NotFoundFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<NotFoundFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(NotFoundFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<NotFoundFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return NotFoundFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<NotFoundFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<NotFoundFailure, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [PolicyDeniedFailure] (arrrrny/zorphy#1167).
final class _PolicyDeniedFailureDescriptor
    implements ZorphyValueDescriptor<PolicyDeniedFailure> {
  const _PolicyDeniedFailureDescriptor._();

  static final List<ZorphyDescriptorField<PolicyDeniedFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<PolicyDeniedFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<PolicyDeniedFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<PolicyDeniedFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<PolicyDeniedFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    PolicyDeniedFailure.messagePointer,
    PolicyDeniedFailure.traceIdPointer,
    PolicyDeniedFailure.isRetryablePointer,
    PolicyDeniedFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    PolicyDeniedFailure.messagePointer,
    PolicyDeniedFailure.traceIdPointer,
    PolicyDeniedFailure.isRetryablePointer,
    PolicyDeniedFailure.codePointer,
  ];

  String get typeName {
    return 'PolicyDeniedFailure';
  }

  List<ZorphyDescriptorField<PolicyDeniedFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<PolicyDeniedFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<PolicyDeniedFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<PolicyDeniedFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<PolicyDeniedFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(PolicyDeniedFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<PolicyDeniedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return PolicyDeniedFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<PolicyDeniedFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<PolicyDeniedFailure, Object?>?
  _descriptorByPointer(String pointer) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [UnauthenticatedFailure] (arrrrny/zorphy#1167).
final class _UnauthenticatedFailureDescriptor
    implements ZorphyValueDescriptor<UnauthenticatedFailure> {
  const _UnauthenticatedFailureDescriptor._();

  static final List<ZorphyDescriptorField<UnauthenticatedFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
    (ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
      'provider',
      (entity) => entity.provider,
      (entity, value) => entity.copyWith(provider: value as String?),
    )),
    (ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
      'renewalHint',
      (entity) => entity.renewalHint,
      (entity, value) => entity.copyWith(renewalHint: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    UnauthenticatedFailure.messagePointer,
    UnauthenticatedFailure.traceIdPointer,
    UnauthenticatedFailure.isRetryablePointer,
    UnauthenticatedFailure.codePointer,
    UnauthenticatedFailure.providerPointer,
    UnauthenticatedFailure.renewalHintPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    UnauthenticatedFailure.messagePointer,
    UnauthenticatedFailure.traceIdPointer,
    UnauthenticatedFailure.isRetryablePointer,
    UnauthenticatedFailure.codePointer,
    UnauthenticatedFailure.providerPointer,
    UnauthenticatedFailure.renewalHintPointer,
  ];

  String get typeName {
    return 'UnauthenticatedFailure';
  }

  List<ZorphyDescriptorField<UnauthenticatedFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
      ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
        'provider',
        (entity) => entity.provider,
        (entity, value) => entity.copyWith(provider: value as String?),
      ),
      ZorphyDescriptorField<UnauthenticatedFailure, Object?>(
        'renewalHint',
        (entity) => entity.renewalHint,
        (entity, value) => entity.copyWith(renewalHint: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(UnauthenticatedFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<UnauthenticatedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return UnauthenticatedFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<UnauthenticatedFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<UnauthenticatedFailure, Object?>?
  _descriptorByPointer(String pointer) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [StorageFailure] (arrrrny/zorphy#1167).
final class _StorageFailureDescriptor
    implements ZorphyValueDescriptor<StorageFailure> {
  const _StorageFailureDescriptor._();

  static final List<ZorphyDescriptorField<StorageFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<StorageFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<StorageFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<StorageFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<StorageFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    StorageFailure.messagePointer,
    StorageFailure.traceIdPointer,
    StorageFailure.isRetryablePointer,
    StorageFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    StorageFailure.messagePointer,
    StorageFailure.traceIdPointer,
    StorageFailure.isRetryablePointer,
    StorageFailure.codePointer,
  ];

  String get typeName {
    return 'StorageFailure';
  }

  List<ZorphyDescriptorField<StorageFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<StorageFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<StorageFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<StorageFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<StorageFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(StorageFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<StorageFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return StorageFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<StorageFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<StorageFailure, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [UnexpectedFailure] (arrrrny/zorphy#1167).
final class _UnexpectedFailureDescriptor
    implements ZorphyValueDescriptor<UnexpectedFailure> {
  const _UnexpectedFailureDescriptor._();

  static final List<ZorphyDescriptorField<UnexpectedFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<UnexpectedFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<UnexpectedFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<UnexpectedFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<UnexpectedFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    UnexpectedFailure.messagePointer,
    UnexpectedFailure.traceIdPointer,
    UnexpectedFailure.isRetryablePointer,
    UnexpectedFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    UnexpectedFailure.messagePointer,
    UnexpectedFailure.traceIdPointer,
    UnexpectedFailure.isRetryablePointer,
    UnexpectedFailure.codePointer,
  ];

  String get typeName {
    return 'UnexpectedFailure';
  }

  List<ZorphyDescriptorField<UnexpectedFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<UnexpectedFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<UnexpectedFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<UnexpectedFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<UnexpectedFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(UnexpectedFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<UnexpectedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return UnexpectedFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<UnexpectedFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<UnexpectedFailure, Object?>?
  _descriptorByPointer(String pointer) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [SyncCursorRejectedFailure] (arrrrny/zorphy#1167).
final class _SyncCursorRejectedFailureDescriptor
    implements ZorphyValueDescriptor<SyncCursorRejectedFailure> {
  const _SyncCursorRejectedFailureDescriptor._();

  static final List<ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    SyncCursorRejectedFailure.messagePointer,
    SyncCursorRejectedFailure.traceIdPointer,
    SyncCursorRejectedFailure.isRetryablePointer,
    SyncCursorRejectedFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    SyncCursorRejectedFailure.messagePointer,
    SyncCursorRejectedFailure.traceIdPointer,
    SyncCursorRejectedFailure.isRetryablePointer,
    SyncCursorRejectedFailure.codePointer,
  ];

  String get typeName {
    return 'SyncCursorRejectedFailure';
  }

  List<ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(SyncCursorRejectedFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<SyncCursorRejectedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return SyncCursorRejectedFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<SyncCursorRejectedFailure, Object?>?
  _descriptorByPointer(String pointer) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [InterruptedFailure] (arrrrny/zorphy#1167).
final class _InterruptedFailureDescriptor
    implements ZorphyValueDescriptor<InterruptedFailure> {
  const _InterruptedFailureDescriptor._();

  static final List<ZorphyDescriptorField<InterruptedFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<InterruptedFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => entity.copyWith(message: value as String),
    )),
    (ZorphyDescriptorField<InterruptedFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
    (ZorphyDescriptorField<InterruptedFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => entity.copyWith(isRetryable: value as bool),
    )),
    (ZorphyDescriptorField<InterruptedFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => entity.copyWith(code: value as String?),
    )),
    (ZorphyDescriptorField<InterruptedFailure, Object?>(
      'requestId',
      (entity) => entity.requestId,
      (entity, value) => entity.copyWith(requestId: value as String?),
    )),
    (ZorphyDescriptorField<InterruptedFailure, Object?>(
      'partialOutput',
      (entity) => entity.partialOutput,
      (entity, value) =>
          entity.copyWith(partialOutput: value as Map<String, Object?>?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    InterruptedFailure.messagePointer,
    InterruptedFailure.traceIdPointer,
    InterruptedFailure.isRetryablePointer,
    InterruptedFailure.codePointer,
    InterruptedFailure.requestIdPointer,
    InterruptedFailure.partialOutputPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    InterruptedFailure.messagePointer,
    InterruptedFailure.traceIdPointer,
    InterruptedFailure.isRetryablePointer,
    InterruptedFailure.codePointer,
    InterruptedFailure.requestIdPointer,
    InterruptedFailure.partialOutputPointer,
  ];

  String get typeName {
    return 'InterruptedFailure';
  }

  List<ZorphyDescriptorField<InterruptedFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<InterruptedFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => entity.copyWith(message: value as String),
      ),
      ZorphyDescriptorField<InterruptedFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
      ZorphyDescriptorField<InterruptedFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => entity.copyWith(isRetryable: value as bool),
      ),
      ZorphyDescriptorField<InterruptedFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => entity.copyWith(code: value as String?),
      ),
      ZorphyDescriptorField<InterruptedFailure, Object?>(
        'requestId',
        (entity) => entity.requestId,
        (entity, value) => entity.copyWith(requestId: value as String?),
      ),
      ZorphyDescriptorField<InterruptedFailure, Object?>(
        'partialOutput',
        (entity) => entity.partialOutput,
        (entity, value) =>
            entity.copyWith(partialOutput: value as Map<String, Object?>?),
      ),
    ];
  }

  Map<String, Object?> toWire(InterruptedFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<InterruptedFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return InterruptedFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<InterruptedFailure, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<InterruptedFailure, Object?>?
  _descriptorByPointer(String pointer) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

/// The reflection-free value descriptor for [AppFailure] (arrrrny/zorphy#1167).
final class _AppFailureDescriptor implements ZorphyValueDescriptor<AppFailure> {
  const _AppFailureDescriptor._();

  static final List<ZorphyDescriptorField<AppFailure, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<AppFailure, Object?>(
      'message',
      (entity) => entity.message,
      (entity, value) => switch (entity) {
        NetworkFailure _node => _node.copyWith(message: value as String),
        RateLimitFailure _node => _node.copyWith(message: value as String),
        TimeoutFailure _node => _node.copyWith(message: value as String),
        BoundaryViolationFailure _node => _node.copyWith(
          message: value as String,
        ),
        CancelledFailure _node => _node.copyWith(message: value as String),
        CompositeAbortFailure _node => _node.copyWith(message: value as String),
        ConflictFailure _node => _node.copyWith(message: value as String),
        NotFoundFailure _node => _node.copyWith(message: value as String),
        PolicyDeniedFailure _node => _node.copyWith(message: value as String),
        UnauthenticatedFailure _node => _node.copyWith(
          message: value as String,
        ),
        StorageFailure _node => _node.copyWith(message: value as String),
        UnexpectedFailure _node => _node.copyWith(message: value as String),
        SyncCursorRejectedFailure _node => _node.copyWith(
          message: value as String,
        ),
        InterruptedFailure _node => _node.copyWith(message: value as String),
      },
    )),
    (ZorphyDescriptorField<AppFailure, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => switch (entity) {
        NetworkFailure _node => _node.copyWith(traceId: value as String?),
        RateLimitFailure _node => _node.copyWith(traceId: value as String?),
        TimeoutFailure _node => _node.copyWith(traceId: value as String?),
        BoundaryViolationFailure _node => _node.copyWith(
          traceId: value as String?,
        ),
        CancelledFailure _node => _node.copyWith(traceId: value as String?),
        CompositeAbortFailure _node => _node.copyWith(
          traceId: value as String?,
        ),
        ConflictFailure _node => _node.copyWith(traceId: value as String?),
        NotFoundFailure _node => _node.copyWith(traceId: value as String?),
        PolicyDeniedFailure _node => _node.copyWith(traceId: value as String?),
        UnauthenticatedFailure _node => _node.copyWith(
          traceId: value as String?,
        ),
        StorageFailure _node => _node.copyWith(traceId: value as String?),
        UnexpectedFailure _node => _node.copyWith(traceId: value as String?),
        SyncCursorRejectedFailure _node => _node.copyWith(
          traceId: value as String?,
        ),
        InterruptedFailure _node => _node.copyWith(traceId: value as String?),
      },
    )),
    (ZorphyDescriptorField<AppFailure, Object?>(
      'isRetryable',
      (entity) => entity.isRetryable,
      (entity, value) => switch (entity) {
        NetworkFailure _node => _node.copyWith(isRetryable: value as bool),
        RateLimitFailure _node => _node.copyWith(isRetryable: value as bool),
        TimeoutFailure _node => _node.copyWith(isRetryable: value as bool),
        BoundaryViolationFailure _node => _node.copyWith(
          isRetryable: value as bool,
        ),
        CancelledFailure _node => _node.copyWith(isRetryable: value as bool),
        CompositeAbortFailure _node => _node.copyWith(
          isRetryable: value as bool,
        ),
        ConflictFailure _node => _node.copyWith(isRetryable: value as bool),
        NotFoundFailure _node => _node.copyWith(isRetryable: value as bool),
        PolicyDeniedFailure _node => _node.copyWith(isRetryable: value as bool),
        UnauthenticatedFailure _node => _node.copyWith(
          isRetryable: value as bool,
        ),
        StorageFailure _node => _node.copyWith(isRetryable: value as bool),
        UnexpectedFailure _node => _node.copyWith(isRetryable: value as bool),
        SyncCursorRejectedFailure _node => _node.copyWith(
          isRetryable: value as bool,
        ),
        InterruptedFailure _node => _node.copyWith(isRetryable: value as bool),
      },
    )),
    (ZorphyDescriptorField<AppFailure, Object?>(
      'code',
      (entity) => entity.code,
      (entity, value) => switch (entity) {
        NetworkFailure _node => _node.copyWith(code: value as String?),
        RateLimitFailure _node => _node.copyWith(code: value as String?),
        TimeoutFailure _node => _node.copyWith(code: value as String?),
        BoundaryViolationFailure _node => _node.copyWith(
          code: value as String?,
        ),
        CancelledFailure _node => _node.copyWith(code: value as String?),
        CompositeAbortFailure _node => _node.copyWith(code: value as String?),
        ConflictFailure _node => _node.copyWith(code: value as String?),
        NotFoundFailure _node => _node.copyWith(code: value as String?),
        PolicyDeniedFailure _node => _node.copyWith(code: value as String?),
        UnauthenticatedFailure _node => _node.copyWith(code: value as String?),
        StorageFailure _node => _node.copyWith(code: value as String?),
        UnexpectedFailure _node => _node.copyWith(code: value as String?),
        SyncCursorRejectedFailure _node => _node.copyWith(
          code: value as String?,
        ),
        InterruptedFailure _node => _node.copyWith(code: value as String?),
      },
    )),
  ];

  static final List<String> _descriptorPointers = [
    AppFailure.messagePointer,
    AppFailure.traceIdPointer,
    AppFailure.isRetryablePointer,
    AppFailure.codePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    AppFailure.messagePointer,
    AppFailure.traceIdPointer,
    AppFailure.isRetryablePointer,
    AppFailure.codePointer,
  ];

  String get typeName {
    return 'AppFailure';
  }

  List<ZorphyDescriptorField<AppFailure, Object?>> get fields {
    return [
      ZorphyDescriptorField<AppFailure, Object?>(
        'message',
        (entity) => entity.message,
        (entity, value) => switch (entity) {
          NetworkFailure _node => _node.copyWith(message: value as String),
          RateLimitFailure _node => _node.copyWith(message: value as String),
          TimeoutFailure _node => _node.copyWith(message: value as String),
          BoundaryViolationFailure _node => _node.copyWith(
            message: value as String,
          ),
          CancelledFailure _node => _node.copyWith(message: value as String),
          CompositeAbortFailure _node => _node.copyWith(
            message: value as String,
          ),
          ConflictFailure _node => _node.copyWith(message: value as String),
          NotFoundFailure _node => _node.copyWith(message: value as String),
          PolicyDeniedFailure _node => _node.copyWith(message: value as String),
          UnauthenticatedFailure _node => _node.copyWith(
            message: value as String,
          ),
          StorageFailure _node => _node.copyWith(message: value as String),
          UnexpectedFailure _node => _node.copyWith(message: value as String),
          SyncCursorRejectedFailure _node => _node.copyWith(
            message: value as String,
          ),
          InterruptedFailure _node => _node.copyWith(message: value as String),
        },
      ),
      ZorphyDescriptorField<AppFailure, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => switch (entity) {
          NetworkFailure _node => _node.copyWith(traceId: value as String?),
          RateLimitFailure _node => _node.copyWith(traceId: value as String?),
          TimeoutFailure _node => _node.copyWith(traceId: value as String?),
          BoundaryViolationFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          CancelledFailure _node => _node.copyWith(traceId: value as String?),
          CompositeAbortFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          ConflictFailure _node => _node.copyWith(traceId: value as String?),
          NotFoundFailure _node => _node.copyWith(traceId: value as String?),
          PolicyDeniedFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          UnauthenticatedFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          StorageFailure _node => _node.copyWith(traceId: value as String?),
          UnexpectedFailure _node => _node.copyWith(traceId: value as String?),
          SyncCursorRejectedFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          InterruptedFailure _node => _node.copyWith(traceId: value as String?),
        },
      ),
      ZorphyDescriptorField<AppFailure, Object?>(
        'isRetryable',
        (entity) => entity.isRetryable,
        (entity, value) => switch (entity) {
          NetworkFailure _node => _node.copyWith(isRetryable: value as bool),
          RateLimitFailure _node => _node.copyWith(isRetryable: value as bool),
          TimeoutFailure _node => _node.copyWith(isRetryable: value as bool),
          BoundaryViolationFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          CancelledFailure _node => _node.copyWith(isRetryable: value as bool),
          CompositeAbortFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          ConflictFailure _node => _node.copyWith(isRetryable: value as bool),
          NotFoundFailure _node => _node.copyWith(isRetryable: value as bool),
          PolicyDeniedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          UnauthenticatedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          StorageFailure _node => _node.copyWith(isRetryable: value as bool),
          UnexpectedFailure _node => _node.copyWith(isRetryable: value as bool),
          SyncCursorRejectedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          InterruptedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
        },
      ),
      ZorphyDescriptorField<AppFailure, Object?>(
        'code',
        (entity) => entity.code,
        (entity, value) => switch (entity) {
          NetworkFailure _node => _node.copyWith(code: value as String?),
          RateLimitFailure _node => _node.copyWith(code: value as String?),
          TimeoutFailure _node => _node.copyWith(code: value as String?),
          BoundaryViolationFailure _node => _node.copyWith(
            code: value as String?,
          ),
          CancelledFailure _node => _node.copyWith(code: value as String?),
          CompositeAbortFailure _node => _node.copyWith(code: value as String?),
          ConflictFailure _node => _node.copyWith(code: value as String?),
          NotFoundFailure _node => _node.copyWith(code: value as String?),
          PolicyDeniedFailure _node => _node.copyWith(code: value as String?),
          UnauthenticatedFailure _node => _node.copyWith(
            code: value as String?,
          ),
          StorageFailure _node => _node.copyWith(code: value as String?),
          UnexpectedFailure _node => _node.copyWith(code: value as String?),
          SyncCursorRejectedFailure _node => _node.copyWith(
            code: value as String?,
          ),
          InterruptedFailure _node => _node.copyWith(code: value as String?),
        },
      ),
    ];
  }

  Map<String, Object?> toWire(AppFailure entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<AppFailure> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return AppFailure.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<AppFailure, Object?>? fieldByPath(String jsonPointer) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<AppFailure, Object?>? _descriptorByPointer(
    String pointer,
  ) {
    final trimmed = pointer.startsWith('/') ? pointer.substring(1) : pointer;
    final tokens = trimmed
        .split('/')
        .map((t) => t.replaceAll('~1', '/').replaceAll('~0', '~'))
        .toList();
    final canonical = '/${tokens.join('/')}';
    for (var i = 0; i < _descriptorAllFields.length; i++) {
      if (_descriptorPointers[i] == canonical ||
          _descriptorWirePointers[i] == canonical) {
        return _descriptorAllFields[i];
      }
    }
    return null;
  }
}

extension AppFailureWhenE on AppFailure {
  T when<T>({
    required T Function(NetworkFailure) networkFailure,
    required T Function(RateLimitFailure) rateLimitFailure,
    required T Function(TimeoutFailure) timeoutFailure,
    required T Function(BoundaryViolationFailure) boundaryViolationFailure,
    required T Function(CancelledFailure) cancelledFailure,
    required T Function(CompositeAbortFailure) compositeAbortFailure,
    required T Function(ConflictFailure) conflictFailure,
    required T Function(NotFoundFailure) notFoundFailure,
    required T Function(PolicyDeniedFailure) policyDeniedFailure,
    required T Function(UnauthenticatedFailure) unauthenticatedFailure,
    required T Function(StorageFailure) storageFailure,
    required T Function(UnexpectedFailure) unexpectedFailure,
    required T Function(SyncCursorRejectedFailure) syncCursorRejectedFailure,
    required T Function(InterruptedFailure) interruptedFailure,
  }) {
    return switch (this) {
      NetworkFailure value => networkFailure(value),
      RateLimitFailure value => rateLimitFailure(value),
      TimeoutFailure value => timeoutFailure(value),
      BoundaryViolationFailure value => boundaryViolationFailure(value),
      CancelledFailure value => cancelledFailure(value),
      CompositeAbortFailure value => compositeAbortFailure(value),
      ConflictFailure value => conflictFailure(value),
      NotFoundFailure value => notFoundFailure(value),
      PolicyDeniedFailure value => policyDeniedFailure(value),
      UnauthenticatedFailure value => unauthenticatedFailure(value),
      StorageFailure value => storageFailure(value),
      UnexpectedFailure value => unexpectedFailure(value),
      SyncCursorRejectedFailure value => syncCursorRejectedFailure(value),
      InterruptedFailure value => interruptedFailure(value),
    };
  }

  T maybeWhen<T>({
    T Function(NetworkFailure)? networkFailure,
    T Function(RateLimitFailure)? rateLimitFailure,
    T Function(TimeoutFailure)? timeoutFailure,
    T Function(BoundaryViolationFailure)? boundaryViolationFailure,
    T Function(CancelledFailure)? cancelledFailure,
    T Function(CompositeAbortFailure)? compositeAbortFailure,
    T Function(ConflictFailure)? conflictFailure,
    T Function(NotFoundFailure)? notFoundFailure,
    T Function(PolicyDeniedFailure)? policyDeniedFailure,
    T Function(UnauthenticatedFailure)? unauthenticatedFailure,
    T Function(StorageFailure)? storageFailure,
    T Function(UnexpectedFailure)? unexpectedFailure,
    T Function(SyncCursorRejectedFailure)? syncCursorRejectedFailure,
    T Function(InterruptedFailure)? interruptedFailure,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is NetworkFailure) {
      final callback = networkFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is RateLimitFailure) {
      final callback = rateLimitFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is TimeoutFailure) {
      final callback = timeoutFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is BoundaryViolationFailure) {
      final callback = boundaryViolationFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is CancelledFailure) {
      final callback = cancelledFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is CompositeAbortFailure) {
      final callback = compositeAbortFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is ConflictFailure) {
      final callback = conflictFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is NotFoundFailure) {
      final callback = notFoundFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is PolicyDeniedFailure) {
      final callback = policyDeniedFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is UnauthenticatedFailure) {
      final callback = unauthenticatedFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is StorageFailure) {
      final callback = storageFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is UnexpectedFailure) {
      final callback = unexpectedFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is SyncCursorRejectedFailure) {
      final callback = syncCursorRejectedFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is InterruptedFailure) {
      final callback = interruptedFailure;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension NetworkFailureMorphing on NetworkFailure {
  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter ?? this.retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension RateLimitFailureMorphing on RateLimitFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter ?? this.retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension TimeoutFailureMorphing on TimeoutFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension BoundaryViolationFailureMorphing on BoundaryViolationFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension CancelledFailureMorphing on CancelledFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension CompositeAbortFailureMorphing on CompositeAbortFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension ConflictFailureMorphing on ConflictFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension NotFoundFailureMorphing on NotFoundFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension PolicyDeniedFailureMorphing on PolicyDeniedFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension UnauthenticatedFailureMorphing on UnauthenticatedFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension StorageFailureMorphing on StorageFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension UnexpectedFailureMorphing on UnexpectedFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension SyncCursorRejectedFailureMorphing on SyncCursorRejectedFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  InterruptedFailure changeToInterruptedFailure({
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) {
    return InterruptedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      requestId: requestId,
      partialOutput: partialOutput,
    );
  }
}

extension InterruptedFailureMorphing on InterruptedFailure {
  NetworkFailure changeToNetworkFailure({
    String? traceId,
    String? code,
    int? statusCode,
    Duration? retryAfter,
    Uri? requestUri,
    NetworkFailureReason? reason,
    String? vendorCode,
  }) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      statusCode: statusCode,
      retryAfter: retryAfter,
      requestUri: requestUri,
      reason: reason,
      vendorCode: vendorCode,
    );
  }

  RateLimitFailure changeToRateLimitFailure({
    String? traceId,
    String? code,
    Duration? retryAfter,
    String? scope,
  }) {
    return RateLimitFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      retryAfter: retryAfter,
      scope: scope,
    );
  }

  TimeoutFailure changeToTimeoutFailure({String? traceId, String? code}) {
    return TimeoutFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  BoundaryViolationFailure changeToBoundaryViolationFailure({
    required List<FieldViolation> violations,
    String? traceId,
    String? code,
  }) {
    return BoundaryViolationFailure.fromTrusted(
      message: message,
      violations: violations,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CancelledFailure changeToCancelledFailure({String? traceId, String? code}) {
    return CancelledFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  CompositeAbortFailure changeToCompositeAbortFailure({
    String? traceId,
    String? code,
    required List<AppFailure> failures,
    required int attemptedCompensations,
  }) {
    return CompositeAbortFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      failures: failures,
      attemptedCompensations: attemptedCompensations,
    );
  }

  ConflictFailure changeToConflictFailure({String? traceId, String? code}) {
    return ConflictFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  NotFoundFailure changeToNotFoundFailure({String? traceId, String? code}) {
    return NotFoundFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  PolicyDeniedFailure changeToPolicyDeniedFailure({
    String? traceId,
    String? code,
  }) {
    return PolicyDeniedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnauthenticatedFailure changeToUnauthenticatedFailure({
    String? traceId,
    String? code,
    String? provider,
    String? renewalHint,
  }) {
    return UnauthenticatedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
      provider: provider,
      renewalHint: renewalHint,
    );
  }

  StorageFailure changeToStorageFailure({String? traceId, String? code}) {
    return StorageFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }

  SyncCursorRejectedFailure changeToSyncCursorRejectedFailure({
    String? traceId,
    String? code,
  }) {
    return SyncCursorRejectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }
}

final class AppFailureWireCodecs {
  AppFailureWireCodecs._();

  static final ZorphyWireCodecTable<AppFailure>
  table = ZorphyWireCodecTable<AppFailure>(<ZorphyWireCodecEntry<AppFailure>>[
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'network_failure',
      matches: (Object? value) => value is NetworkFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          NetworkFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              NetworkFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'rate_limit_failure',
      matches: (Object? value) => value is RateLimitFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          RateLimitFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              RateLimitFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'timeout_failure',
      matches: (Object? value) => value is TimeoutFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          TimeoutFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              TimeoutFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'boundary_violation_failure',
      matches: (Object? value) => value is BoundaryViolationFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          BoundaryViolationFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              BoundaryViolationFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'cancelled_failure',
      matches: (Object? value) => value is CancelledFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          CancelledFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              CancelledFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'composite_abort_failure',
      matches: (Object? value) => value is CompositeAbortFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          CompositeAbortFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              CompositeAbortFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'conflict_failure',
      matches: (Object? value) => value is ConflictFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          ConflictFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              ConflictFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'not_found_failure',
      matches: (Object? value) => value is NotFoundFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          NotFoundFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              NotFoundFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'policy_denied_failure',
      matches: (Object? value) => value is PolicyDeniedFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          PolicyDeniedFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              PolicyDeniedFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'unauthenticated_failure',
      matches: (Object? value) => value is UnauthenticatedFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          UnauthenticatedFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              UnauthenticatedFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'storage_failure',
      matches: (Object? value) => value is StorageFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          StorageFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              StorageFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'unexpected_failure',
      matches: (Object? value) => value is UnexpectedFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          UnexpectedFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              UnexpectedFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'sync_cursor_rejected_failure',
      matches: (Object? value) => value is SyncCursorRejectedFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          SyncCursorRejectedFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              SyncCursorRejectedFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<AppFailure>(
      typeName: 'interrupted_failure',
      matches: (Object? value) => value is InterruptedFailure,
      encode: (AppFailure value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          InterruptedFailure.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              InterruptedFailure.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
  ]);
}
