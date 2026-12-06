// dart format width=80
part of 'app_failure.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

sealed class AppFailure implements ZorphyUnionBase {
  const AppFailure();

  factory AppFailure.network({
    required String message,
    String? traceId,
    String? code,
  }) => NetworkFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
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

  factory AppFailure.interrupted({
    required String message,
    String? traceId,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
  }) => InterruptedFailure.fromTrusted(
    message: message,
    traceId: traceId,
    code: code,
    requestId: requestId,
    partialOutput: partialOutput,
    isRetryable: true,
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

  factory AppFailure.from(Object error, [StackTrace? stackTrace]) {
    if (error is AppFailure) return error;
    final message = error.toString();
    _failureLog.warning(
      'Normalizing a raw error into an AppFailure',
      error,
      stackTrace,
    );
    if (error is TimeoutException) {
      return TimeoutFailure.fromTrusted(message: message, isRetryable: true);
    }
    return UnexpectedFailure.fromTrusted(message: message, isRetryable: false);
  }

  String get message;
  String? get traceId;
  bool get isRetryable;
  String? get code;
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
      }
    }
    return BoundaryErr<AppFailure>(
      targetType: 'AppFailure',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected:
              'String (one of: network_failure, timeout_failure, boundary_violation_failure, cancelled_failure, interrupted_failure, composite_abort_failure, conflict_failure, not_found_failure, policy_denied_failure, storage_failure, unexpected_failure)',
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
      '/message' => ZorphyLens<AppFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(message: value as String),
          TimeoutFailure _node => _node.copyWith(message: value as String),
          BoundaryViolationFailure _node => _node.copyWith(
            message: value as String,
          ),
          CancelledFailure _node => _node.copyWith(message: value as String),
          InterruptedFailure _node => _node.copyWith(message: value as String),
          CompositeAbortFailure _node => _node.copyWith(
            message: value as String,
          ),
          ConflictFailure _node => _node.copyWith(message: value as String),
          NotFoundFailure _node => _node.copyWith(message: value as String),
          PolicyDeniedFailure _node => _node.copyWith(message: value as String),
          StorageFailure _node => _node.copyWith(message: value as String),
          UnexpectedFailure _node => _node.copyWith(message: value as String),
        },
      ),
      '/traceId' => ZorphyLens<AppFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(traceId: value as String?),
          TimeoutFailure _node => _node.copyWith(traceId: value as String?),
          BoundaryViolationFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          CancelledFailure _node => _node.copyWith(traceId: value as String?),
          InterruptedFailure _node => _node.copyWith(traceId: value as String?),
          CompositeAbortFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          ConflictFailure _node => _node.copyWith(traceId: value as String?),
          NotFoundFailure _node => _node.copyWith(traceId: value as String?),
          PolicyDeniedFailure _node => _node.copyWith(
            traceId: value as String?,
          ),
          StorageFailure _node => _node.copyWith(traceId: value as String?),
          UnexpectedFailure _node => _node.copyWith(traceId: value as String?),
        },
      ),
      '/isRetryable' => ZorphyLens<AppFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(isRetryable: value as bool),
          TimeoutFailure _node => _node.copyWith(isRetryable: value as bool),
          BoundaryViolationFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          CancelledFailure _node => _node.copyWith(isRetryable: value as bool),
          InterruptedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          CompositeAbortFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          ConflictFailure _node => _node.copyWith(isRetryable: value as bool),
          NotFoundFailure _node => _node.copyWith(isRetryable: value as bool),
          PolicyDeniedFailure _node => _node.copyWith(
            isRetryable: value as bool,
          ),
          StorageFailure _node => _node.copyWith(isRetryable: value as bool),
          UnexpectedFailure _node => _node.copyWith(isRetryable: value as bool),
        },
      ),
      '/code' => ZorphyLens<AppFailure, Object?>(
        path: '/code',
        get: (root) => root.code,
        set: (root, value) => switch (root) {
          NetworkFailure _node => _node.copyWith(code: value as String?),
          TimeoutFailure _node => _node.copyWith(code: value as String?),
          BoundaryViolationFailure _node => _node.copyWith(
            code: value as String?,
          ),
          CancelledFailure _node => _node.copyWith(code: value as String?),
          InterruptedFailure _node => _node.copyWith(code: value as String?),
          CompositeAbortFailure _node => _node.copyWith(code: value as String?),
          ConflictFailure _node => _node.copyWith(code: value as String?),
          NotFoundFailure _node => _node.copyWith(code: value as String?),
          PolicyDeniedFailure _node => _node.copyWith(code: value as String?),
          StorageFailure _node => _node.copyWith(code: value as String?),
          UnexpectedFailure _node => _node.copyWith(code: value as String?),
        },
      ),
      '/violations' => ZorphyLens<AppFailure, Object?>(
        path: '/violations',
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
      '/requestId' => ZorphyLens<AppFailure, Object?>(
        path: '/requestId',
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
      '/partialOutput' => ZorphyLens<AppFailure, Object?>(
        path: '/partialOutput',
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
      '/failures' => ZorphyLens<AppFailure, Object?>(
        path: '/failures',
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
      '/attemptedCompensations' => ZorphyLens<AppFailure, Object?>(
        path: '/attemptedCompensations',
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
      _ => null,
    };
  }
}

final class NetworkFailure extends AppFailure implements ZorphyUnionBase {
  const NetworkFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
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

  static const NetworkFailureLenses lenses = NetworkFailureLenses();

  NetworkFailureCopyWith get copyWith => _NetworkFailureCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NetworkFailure &&
        this.message == other.message &&
        this.traceId == other.traceId &&
        this.isRetryable == other.isRetryable &&
        this.code == other.code;
  }

  @override
  int get hashCode => Object.hashAll([message, traceId, isRetryable, code]);

  @override
  String toString() =>
      'NetworkFailure(message: ${message}, traceId: ${traceId}, isRetryable: ${isRetryable}, code: ${code})';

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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding NetworkFailure',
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
    return map;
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
      '/message' => ZorphyLens<NetworkFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<NetworkFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<NetworkFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<NetworkFailure, Object?>(
        path: '/code',
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class NetworkFailureCopyWith {
  NetworkFailure call({
    String? message,
    String? traceId,
    bool? isRetryable,
    String? code,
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
    );
  }
}

final class TimeoutFailure extends AppFailure implements ZorphyUnionBase {
  const TimeoutFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding TimeoutFailure',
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
      '/message' => ZorphyLens<TimeoutFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<TimeoutFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<TimeoutFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<TimeoutFailure, Object?>(
        path: '/code',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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
    implements ZorphyUnionBase {
  BoundaryViolationFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
    this.code,
    required List<FieldViolation> violations,
  }) : violations = List<FieldViolation>.of(violations);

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
      '/message',
      violations,
    );
    final Object? raw_violations = rawMap['violations'];
    List<FieldViolation>? _violations;
    final list_violations = _boundaryList(
      raw_violations,
      '/violations',
      violations,
    );
    if (list_violations != null) {
      final decoded_violations = <FieldViolation>[];
      for (var i = 0; i < list_violations.length; i++) {
        final path_violations = '/violations' + '[$i]';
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
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding BoundaryViolationFailure',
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
      '/message' => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/violations' => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: '/violations',
        get: (root) => root.violations,
        set: (root, value) =>
            root.copyWith(violations: value as List<FieldViolation>),
      ),
      '/traceId' => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<BoundaryViolationFailure, Object?>(
        path: '/code',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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

final class CancelledFailure extends AppFailure implements ZorphyUnionBase {
  const CancelledFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding CancelledFailure',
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
      '/message' => ZorphyLens<CancelledFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<CancelledFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<CancelledFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<CancelledFailure, Object?>(
        path: '/code',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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

final class InterruptedFailure extends AppFailure implements ZorphyUnionBase {
  InterruptedFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
    this.code,
    this.requestId,
    Map<String, Object?>? partialOutput,
  }) : partialOutput = partialOutput == null
           ? null
           : Map<String, Object?>.of(partialOutput);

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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
    }
    final Object? raw_requestId = rawMap['requestId'];
    String? _requestId;
    if (raw_requestId != null) {
      _requestId = _boundaryAs<String>(raw_requestId, '/requestId', violations);
    }
    final Object? raw_partialOutput = rawMap['partialOutput'];
    Map<String, Object?>? _partialOutput;
    if (raw_partialOutput != null) {
      final map_partialOutput = _boundaryObject(
        raw_partialOutput,
        '/partialOutput',
        violations,
      );
      if (map_partialOutput != null) {
        final decoded_partialOutput = <String, Object?>{};
        for (final entry in map_partialOutput.entries) {
          final path_partialOutput =
              '/partialOutput' + '/' + ZorphyPatchWire.pointerToken(entry.key);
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
        isRetryable: _isRetryable!,
        code: _code,
        requestId: _requestId,
        partialOutput: _partialOutput,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding InterruptedFailure',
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
      '/message' => ZorphyLens<InterruptedFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<InterruptedFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<InterruptedFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<InterruptedFailure, Object?>(
        path: '/code',
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      '/requestId' => ZorphyLens<InterruptedFailure, Object?>(
        path: '/requestId',
        get: (root) => root.requestId,
        set: (root, value) => root.copyWith(requestId: value as String?),
      ),
      '/partialOutput' => ZorphyLens<InterruptedFailure, Object?>(
        path: '/partialOutput',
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
    String? traceId,
    bool? isRetryable,
    String? code,
    String? requestId,
    Map<String, Object?>? partialOutput,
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

final class CompositeAbortFailure extends AppFailure
    implements ZorphyUnionBase {
  CompositeAbortFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
    this.code,
    required List<AppFailure> failures,
    required this.attemptedCompensations,
  }) : failures = List<AppFailure>.of(failures);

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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
    }
    final Object? raw_failures = rawMap['failures'];
    List<AppFailure>? _failures;
    final list_failures = _boundaryList(raw_failures, '/failures', violations);
    if (list_failures != null) {
      final decoded_failures = <AppFailure>[];
      for (var i = 0; i < list_failures.length; i++) {
        final path_failures = '/failures' + '[$i]';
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
      '/attemptedCompensations',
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
        isRetryable: _isRetryable!,
        code: _code,
        failures: _failures!,
        attemptedCompensations: _attemptedCompensations!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding CompositeAbortFailure',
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
      '/message' => ZorphyLens<CompositeAbortFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<CompositeAbortFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<CompositeAbortFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<CompositeAbortFailure, Object?>(
        path: '/code',
        get: (root) => root.code,
        set: (root, value) => root.copyWith(code: value as String?),
      ),
      '/failures' => ZorphyLens<CompositeAbortFailure, Object?>(
        path: '/failures',
        get: (root) => root.failures,
        set: (root, value) =>
            root.copyWith(failures: value as List<AppFailure>),
      ),
      '/attemptedCompensations' => ZorphyLens<CompositeAbortFailure, Object?>(
        path: '/attemptedCompensations',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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

final class ConflictFailure extends AppFailure implements ZorphyUnionBase {
  const ConflictFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ConflictFailure',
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
      '/message' => ZorphyLens<ConflictFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<ConflictFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<ConflictFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<ConflictFailure, Object?>(
        path: '/code',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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

final class NotFoundFailure extends AppFailure implements ZorphyUnionBase {
  const NotFoundFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding NotFoundFailure',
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
      '/message' => ZorphyLens<NotFoundFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<NotFoundFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<NotFoundFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<NotFoundFailure, Object?>(
        path: '/code',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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

final class PolicyDeniedFailure extends AppFailure implements ZorphyUnionBase {
  const PolicyDeniedFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding PolicyDeniedFailure',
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
      '/message' => ZorphyLens<PolicyDeniedFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<PolicyDeniedFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<PolicyDeniedFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<PolicyDeniedFailure, Object?>(
        path: '/code',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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

final class StorageFailure extends AppFailure implements ZorphyUnionBase {
  const StorageFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding StorageFailure',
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
      '/message' => ZorphyLens<StorageFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<StorageFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<StorageFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<StorageFailure, Object?>(
        path: '/code',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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

final class UnexpectedFailure extends AppFailure implements ZorphyUnionBase {
  const UnexpectedFailure.fromTrusted({
    required this.message,
    this.traceId,
    required this.isRetryable,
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
      '/message',
      violations,
    );
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, '/traceId', violations);
    }
    final Object? raw_isRetryable = rawMap['isRetryable'];
    final bool? _isRetryable = _boundaryAs<bool>(
      raw_isRetryable,
      '/isRetryable',
      violations,
    );
    final Object? raw_code = rawMap['code'];
    String? _code;
    if (raw_code != null) {
      _code = _boundaryAs<String>(raw_code, '/code', violations);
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
        isRetryable: _isRetryable!,
        code: _code,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding UnexpectedFailure',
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
      '/message' => ZorphyLens<UnexpectedFailure, Object?>(
        path: '/message',
        get: (root) => root.message,
        set: (root, value) => root.copyWith(message: value as String),
      ),
      '/traceId' => ZorphyLens<UnexpectedFailure, Object?>(
        path: '/traceId',
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      '/isRetryable' => ZorphyLens<UnexpectedFailure, Object?>(
        path: '/isRetryable',
        get: (root) => root.isRetryable,
        set: (root, value) => root.copyWith(isRetryable: value as bool),
      ),
      '/code' => ZorphyLens<UnexpectedFailure, Object?>(
        path: '/code',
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
    String? traceId,
    bool? isRetryable,
    String? code,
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

class AppFailureMockData {
  AppFailureMockData._();

  static AppFailure single({int seed = 0}) {
    return switch (seed % 11) {
      0 => NetworkFailureMockData.single(seed: seed),
      1 => TimeoutFailureMockData.single(seed: seed),
      2 => BoundaryViolationFailureMockData.single(seed: seed),
      3 => CancelledFailureMockData.single(seed: seed),
      4 => InterruptedFailureMockData.single(seed: seed),
      5 => CompositeAbortFailureMockData.single(seed: seed),
      6 => ConflictFailureMockData.single(seed: seed),
      7 => NotFoundFailureMockData.single(seed: seed),
      8 => PolicyDeniedFailureMockData.single(seed: seed),
      9 => StorageFailureMockData.single(seed: seed),
      10 => UnexpectedFailureMockData.single(seed: seed),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static List<AppFailure> list({int count = 10}) {
    return List<AppFailure>.generate(count, (index) => single(seed: index));
  }
}

class NetworkFailureMockData {
  NetworkFailureMockData._();

  static NetworkFailure single({int seed = 0}) {
    return NetworkFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<NetworkFailure> list({int count = 10}) {
    return List<NetworkFailure>.generate(count, (index) => single(seed: index));
  }
}

class TimeoutFailureMockData {
  TimeoutFailureMockData._();

  static TimeoutFailure single({int seed = 0}) {
    return TimeoutFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<TimeoutFailure> list({int count = 10}) {
    return List<TimeoutFailure>.generate(count, (index) => single(seed: index));
  }
}

class BoundaryViolationFailureMockData {
  BoundaryViolationFailureMockData._();

  static BoundaryViolationFailure single({int seed = 0}) {
    return BoundaryViolationFailure.fromTrusted(
      message: 'message-${seed}',
      violations: [],
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<BoundaryViolationFailure> list({int count = 10}) {
    return List<BoundaryViolationFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CancelledFailureMockData {
  CancelledFailureMockData._();

  static CancelledFailure single({int seed = 0}) {
    return CancelledFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<CancelledFailure> list({int count = 10}) {
    return List<CancelledFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class InterruptedFailureMockData {
  InterruptedFailureMockData._();

  static InterruptedFailure single({int seed = 0}) {
    return InterruptedFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
      requestId: 'requestid-${seed}',
      partialOutput: {},
    );
  }

  static List<InterruptedFailure> list({int count = 10}) {
    return List<InterruptedFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CompositeAbortFailureMockData {
  CompositeAbortFailureMockData._();

  static CompositeAbortFailure single({int seed = 0}) {
    return CompositeAbortFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
      failures: [],
      attemptedCompensations: seed % 97 + 997,
    );
  }

  static List<CompositeAbortFailure> list({int count = 10}) {
    return List<CompositeAbortFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ConflictFailureMockData {
  ConflictFailureMockData._();

  static ConflictFailure single({int seed = 0}) {
    return ConflictFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<ConflictFailure> list({int count = 10}) {
    return List<ConflictFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class NotFoundFailureMockData {
  NotFoundFailureMockData._();

  static NotFoundFailure single({int seed = 0}) {
    return NotFoundFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<NotFoundFailure> list({int count = 10}) {
    return List<NotFoundFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class PolicyDeniedFailureMockData {
  PolicyDeniedFailureMockData._();

  static PolicyDeniedFailure single({int seed = 0}) {
    return PolicyDeniedFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<PolicyDeniedFailure> list({int count = 10}) {
    return List<PolicyDeniedFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class StorageFailureMockData {
  StorageFailureMockData._();

  static StorageFailure single({int seed = 0}) {
    return StorageFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<StorageFailure> list({int count = 10}) {
    return List<StorageFailure>.generate(count, (index) => single(seed: index));
  }
}

class UnexpectedFailureMockData {
  UnexpectedFailureMockData._();

  static UnexpectedFailure single({int seed = 0}) {
    return UnexpectedFailure.fromTrusted(
      message: 'message-${seed}',
      traceId: 'traceid-${seed}',
      isRetryable: seed.isEven,
      code: 'code-${seed}',
    );
  }

  static List<UnexpectedFailure> list({int count = 10}) {
    return List<UnexpectedFailure>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

String _boundaryDescribe(Object? value) {
  if (value == null) return 'null';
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
  if (value is T) return value;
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
  if (value is Map<String, Object?>) return value;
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
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.of(value);
  violations.add(
    FieldViolation(
      path: path,
      expected: 'List<Object?>',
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
        path: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(NetworkFailure root) => root.message;

  static NetworkFailure _setMessage(NetworkFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<NetworkFailure, String?> get traceId =>
      const ZorphyLens<NetworkFailure, String?>(
        path: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(NetworkFailure root) => root.traceId;

  static NetworkFailure _setTraceId(NetworkFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<NetworkFailure, bool> get isRetryable =>
      const ZorphyLens<NetworkFailure, bool>(
        path: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(NetworkFailure root) => root.isRetryable;

  static NetworkFailure _setIsRetryable(NetworkFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<NetworkFailure, String?> get code =>
      const ZorphyLens<NetworkFailure, String?>(
        path: '/code',
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(NetworkFailure root) => root.code;

  static NetworkFailure _setCode(NetworkFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed lenses over [TimeoutFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `TimeoutFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class TimeoutFailureLenses {
  const TimeoutFailureLenses();

  ZorphyLens<TimeoutFailure, String> get message =>
      const ZorphyLens<TimeoutFailure, String>(
        path: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(TimeoutFailure root) => root.message;

  static TimeoutFailure _setMessage(TimeoutFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<TimeoutFailure, String?> get traceId =>
      const ZorphyLens<TimeoutFailure, String?>(
        path: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(TimeoutFailure root) => root.traceId;

  static TimeoutFailure _setTraceId(TimeoutFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<TimeoutFailure, bool> get isRetryable =>
      const ZorphyLens<TimeoutFailure, bool>(
        path: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(TimeoutFailure root) => root.isRetryable;

  static TimeoutFailure _setIsRetryable(TimeoutFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<TimeoutFailure, String?> get code =>
      const ZorphyLens<TimeoutFailure, String?>(
        path: '/code',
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
        path: '/message',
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
        path: '/violations',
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
        path: '/traceId',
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
        path: '/isRetryable',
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
        path: '/code',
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
        path: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(CancelledFailure root) => root.message;

  static CancelledFailure _setMessage(CancelledFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<CancelledFailure, String?> get traceId =>
      const ZorphyLens<CancelledFailure, String?>(
        path: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(CancelledFailure root) => root.traceId;

  static CancelledFailure _setTraceId(CancelledFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<CancelledFailure, bool> get isRetryable =>
      const ZorphyLens<CancelledFailure, bool>(
        path: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(CancelledFailure root) => root.isRetryable;

  static CancelledFailure _setIsRetryable(CancelledFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<CancelledFailure, String?> get code =>
      const ZorphyLens<CancelledFailure, String?>(
        path: '/code',
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(CancelledFailure root) => root.code;

  static CancelledFailure _setCode(CancelledFailure root, String? value) =>
      root.copyWith(code: value);
}

/// Typed lenses over [InterruptedFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `InterruptedFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class InterruptedFailureLenses {
  const InterruptedFailureLenses();

  ZorphyLens<InterruptedFailure, String> get message =>
      const ZorphyLens<InterruptedFailure, String>(
        path: '/message',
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
        path: '/traceId',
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
        path: '/isRetryable',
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
        path: '/code',
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(InterruptedFailure root) => root.code;

  static InterruptedFailure _setCode(InterruptedFailure root, String? value) =>
      root.copyWith(code: value);

  ZorphyLens<InterruptedFailure, String?> get requestId =>
      const ZorphyLens<InterruptedFailure, String?>(
        path: '/requestId',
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
        path: '/partialOutput',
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

/// Typed lenses over [CompositeAbortFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CompositeAbortFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CompositeAbortFailureLenses {
  const CompositeAbortFailureLenses();

  ZorphyLens<CompositeAbortFailure, String> get message =>
      const ZorphyLens<CompositeAbortFailure, String>(
        path: '/message',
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
        path: '/traceId',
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
        path: '/isRetryable',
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
        path: '/code',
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
        path: '/failures',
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
        path: '/attemptedCompensations',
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
        path: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(ConflictFailure root) => root.message;

  static ConflictFailure _setMessage(ConflictFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<ConflictFailure, String?> get traceId =>
      const ZorphyLens<ConflictFailure, String?>(
        path: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(ConflictFailure root) => root.traceId;

  static ConflictFailure _setTraceId(ConflictFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<ConflictFailure, bool> get isRetryable =>
      const ZorphyLens<ConflictFailure, bool>(
        path: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(ConflictFailure root) => root.isRetryable;

  static ConflictFailure _setIsRetryable(ConflictFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<ConflictFailure, String?> get code =>
      const ZorphyLens<ConflictFailure, String?>(
        path: '/code',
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
        path: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(NotFoundFailure root) => root.message;

  static NotFoundFailure _setMessage(NotFoundFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<NotFoundFailure, String?> get traceId =>
      const ZorphyLens<NotFoundFailure, String?>(
        path: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(NotFoundFailure root) => root.traceId;

  static NotFoundFailure _setTraceId(NotFoundFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<NotFoundFailure, bool> get isRetryable =>
      const ZorphyLens<NotFoundFailure, bool>(
        path: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(NotFoundFailure root) => root.isRetryable;

  static NotFoundFailure _setIsRetryable(NotFoundFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<NotFoundFailure, String?> get code =>
      const ZorphyLens<NotFoundFailure, String?>(
        path: '/code',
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
        path: '/message',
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
        path: '/traceId',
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
        path: '/isRetryable',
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
        path: '/code',
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(PolicyDeniedFailure root) => root.code;

  static PolicyDeniedFailure _setCode(
    PolicyDeniedFailure root,
    String? value,
  ) => root.copyWith(code: value);
}

/// Typed lenses over [StorageFailure] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `StorageFailure.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class StorageFailureLenses {
  const StorageFailureLenses();

  ZorphyLens<StorageFailure, String> get message =>
      const ZorphyLens<StorageFailure, String>(
        path: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(StorageFailure root) => root.message;

  static StorageFailure _setMessage(StorageFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<StorageFailure, String?> get traceId =>
      const ZorphyLens<StorageFailure, String?>(
        path: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(StorageFailure root) => root.traceId;

  static StorageFailure _setTraceId(StorageFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<StorageFailure, bool> get isRetryable =>
      const ZorphyLens<StorageFailure, bool>(
        path: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static bool _getIsRetryable(StorageFailure root) => root.isRetryable;

  static StorageFailure _setIsRetryable(StorageFailure root, bool value) =>
      root.copyWith(isRetryable: value);

  ZorphyLens<StorageFailure, String?> get code =>
      const ZorphyLens<StorageFailure, String?>(
        path: '/code',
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
        path: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static String _getMessage(UnexpectedFailure root) => root.message;

  static UnexpectedFailure _setMessage(UnexpectedFailure root, String value) =>
      root.copyWith(message: value);

  ZorphyLens<UnexpectedFailure, String?> get traceId =>
      const ZorphyLens<UnexpectedFailure, String?>(
        path: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(UnexpectedFailure root) => root.traceId;

  static UnexpectedFailure _setTraceId(UnexpectedFailure root, String? value) =>
      root.copyWith(traceId: value);

  ZorphyLens<UnexpectedFailure, bool> get isRetryable =>
      const ZorphyLens<UnexpectedFailure, bool>(
        path: '/isRetryable',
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
        path: '/code',
        get: _getCode,
        set: _setCode,
      );

  static String? _getCode(UnexpectedFailure root) => root.code;

  static UnexpectedFailure _setCode(UnexpectedFailure root, String? value) =>
      root.copyWith(code: value);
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<NetworkFailure, String?> traceId =
      ZorphyField<NetworkFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<NetworkFailure, bool> isRetryable =
      ZorphyField<NetworkFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<NetworkFailure, String?> code =
      ZorphyField<NetworkFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
        get: _getCode,
        set: _setCode,
      );

  static final List<ZorphyField<NetworkFailure, Object?>> all =
      List.unmodifiable([
        message.asObject,
        traceId.asObject,
        isRetryable.asObject,
        code.asObject,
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<TimeoutFailure, String?> traceId =
      ZorphyField<TimeoutFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<TimeoutFailure, bool> isRetryable =
      ZorphyField<TimeoutFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<TimeoutFailure, String?> code =
      ZorphyField<TimeoutFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<BoundaryViolationFailure, List<FieldViolation>>
  violations = ZorphyField<BoundaryViolationFailure, List<FieldViolation>>(
    name: 'violations',
    jsonKey: 'violations',
    pointer: '/violations',
    get: _getViolations,
    set: _setViolations,
  );

  static const ZorphyField<BoundaryViolationFailure, String?> traceId =
      ZorphyField<BoundaryViolationFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<BoundaryViolationFailure, bool> isRetryable =
      ZorphyField<BoundaryViolationFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<BoundaryViolationFailure, String?> code =
      ZorphyField<BoundaryViolationFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<CancelledFailure, String?> traceId =
      ZorphyField<CancelledFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<CancelledFailure, bool> isRetryable =
      ZorphyField<CancelledFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<CancelledFailure, String?> code =
      ZorphyField<CancelledFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<InterruptedFailure, String?> traceId =
      ZorphyField<InterruptedFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<InterruptedFailure, bool> isRetryable =
      ZorphyField<InterruptedFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<InterruptedFailure, String?> code =
      ZorphyField<InterruptedFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
        get: _getCode,
        set: _setCode,
      );

  static const ZorphyField<InterruptedFailure, String?> requestId =
      ZorphyField<InterruptedFailure, String?>(
        name: 'requestId',
        jsonKey: 'requestId',
        pointer: '/requestId',
        get: _getRequestId,
        set: _setRequestId,
      );

  static const ZorphyField<InterruptedFailure, Map<String, Object?>?>
  partialOutput = ZorphyField<InterruptedFailure, Map<String, Object?>?>(
    name: 'partialOutput',
    jsonKey: 'partialOutput',
    pointer: '/partialOutput',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<CompositeAbortFailure, String?> traceId =
      ZorphyField<CompositeAbortFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<CompositeAbortFailure, bool> isRetryable =
      ZorphyField<CompositeAbortFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<CompositeAbortFailure, String?> code =
      ZorphyField<CompositeAbortFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
        get: _getCode,
        set: _setCode,
      );

  static const ZorphyField<CompositeAbortFailure, List<AppFailure>> failures =
      ZorphyField<CompositeAbortFailure, List<AppFailure>>(
        name: 'failures',
        jsonKey: 'failures',
        pointer: '/failures',
        get: _getFailures,
        set: _setFailures,
      );

  static const ZorphyField<CompositeAbortFailure, int> attemptedCompensations =
      ZorphyField<CompositeAbortFailure, int>(
        name: 'attemptedCompensations',
        jsonKey: 'attemptedCompensations',
        pointer: '/attemptedCompensations',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<ConflictFailure, String?> traceId =
      ZorphyField<ConflictFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<ConflictFailure, bool> isRetryable =
      ZorphyField<ConflictFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<ConflictFailure, String?> code =
      ZorphyField<ConflictFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<NotFoundFailure, String?> traceId =
      ZorphyField<NotFoundFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<NotFoundFailure, bool> isRetryable =
      ZorphyField<NotFoundFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<NotFoundFailure, String?> code =
      ZorphyField<NotFoundFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<PolicyDeniedFailure, String?> traceId =
      ZorphyField<PolicyDeniedFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<PolicyDeniedFailure, bool> isRetryable =
      ZorphyField<PolicyDeniedFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<PolicyDeniedFailure, String?> code =
      ZorphyField<PolicyDeniedFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<StorageFailure, String?> traceId =
      ZorphyField<StorageFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<StorageFailure, bool> isRetryable =
      ZorphyField<StorageFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<StorageFailure, String?> code =
      ZorphyField<StorageFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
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
        pointer: '/message',
        get: _getMessage,
        set: _setMessage,
      );

  static const ZorphyField<UnexpectedFailure, String?> traceId =
      ZorphyField<UnexpectedFailure, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: '/traceId',
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<UnexpectedFailure, bool> isRetryable =
      ZorphyField<UnexpectedFailure, bool>(
        name: 'isRetryable',
        jsonKey: 'isRetryable',
        pointer: '/isRetryable',
        get: _getIsRetryable,
        set: _setIsRetryable,
      );

  static const ZorphyField<UnexpectedFailure, String?> code =
      ZorphyField<UnexpectedFailure, String?>(
        name: 'code',
        jsonKey: 'code',
        pointer: '/code',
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

extension AppFailureWhenE on AppFailure {
  T when<T>({
    required T Function(NetworkFailure) networkFailure,
    required T Function(TimeoutFailure) timeoutFailure,
    required T Function(BoundaryViolationFailure) boundaryViolationFailure,
    required T Function(CancelledFailure) cancelledFailure,
    required T Function(InterruptedFailure) interruptedFailure,
    required T Function(CompositeAbortFailure) compositeAbortFailure,
    required T Function(ConflictFailure) conflictFailure,
    required T Function(NotFoundFailure) notFoundFailure,
    required T Function(PolicyDeniedFailure) policyDeniedFailure,
    required T Function(StorageFailure) storageFailure,
    required T Function(UnexpectedFailure) unexpectedFailure,
  }) {
    return switch (this) {
      NetworkFailure value => networkFailure(value),
      TimeoutFailure value => timeoutFailure(value),
      BoundaryViolationFailure value => boundaryViolationFailure(value),
      CancelledFailure value => cancelledFailure(value),
      InterruptedFailure value => interruptedFailure(value),
      CompositeAbortFailure value => compositeAbortFailure(value),
      ConflictFailure value => conflictFailure(value),
      NotFoundFailure value => notFoundFailure(value),
      PolicyDeniedFailure value => policyDeniedFailure(value),
      StorageFailure value => storageFailure(value),
      UnexpectedFailure value => unexpectedFailure(value),
    };
  }

  T maybeWhen<T>({
    T Function(NetworkFailure)? networkFailure,
    T Function(TimeoutFailure)? timeoutFailure,
    T Function(BoundaryViolationFailure)? boundaryViolationFailure,
    T Function(CancelledFailure)? cancelledFailure,
    T Function(InterruptedFailure)? interruptedFailure,
    T Function(CompositeAbortFailure)? compositeAbortFailure,
    T Function(ConflictFailure)? conflictFailure,
    T Function(NotFoundFailure)? notFoundFailure,
    T Function(PolicyDeniedFailure)? policyDeniedFailure,
    T Function(StorageFailure)? storageFailure,
    T Function(UnexpectedFailure)? unexpectedFailure,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is NetworkFailure) {
      final callback = networkFailure;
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
    if (self is InterruptedFailure) {
      final callback = interruptedFailure;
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
    if (self is StorageFailure) {
      final callback = storageFailure;
      return callback == null ? orElse() : callback(self);
    }
    if (self is UnexpectedFailure) {
      final callback = unexpectedFailure;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension NetworkFailureMorphing on NetworkFailure {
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
}

extension TimeoutFailureMorphing on TimeoutFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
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
}

extension BoundaryViolationFailureMorphing on BoundaryViolationFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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
}

extension CancelledFailureMorphing on CancelledFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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
}

extension InterruptedFailureMorphing on InterruptedFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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
}

extension CompositeAbortFailureMorphing on CompositeAbortFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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
}

extension ConflictFailureMorphing on ConflictFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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
}

extension NotFoundFailureMorphing on NotFoundFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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
}

extension PolicyDeniedFailureMorphing on PolicyDeniedFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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
}

extension StorageFailureMorphing on StorageFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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

  UnexpectedFailure changeToUnexpectedFailure({String? traceId, String? code}) {
    return UnexpectedFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
    );
  }
}

extension UnexpectedFailureMorphing on UnexpectedFailure {
  NetworkFailure changeToNetworkFailure({String? traceId, String? code}) {
    return NetworkFailure.fromTrusted(
      message: message,
      traceId: traceId ?? this.traceId,
      isRetryable: isRetryable,
      code: code ?? this.code,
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
}
