// dart format width=80
part of 'async_slice.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

sealed class AsyncSlice<T>
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const AsyncSlice();

  const factory AsyncSlice.idle() = AsyncSliceIdle.fromTrusted;

  const factory AsyncSlice.loading() = AsyncSliceLoading.fromTrusted;

  const factory AsyncSlice.ready({
    required T data,
    required bool isRefreshing,
  }) = AsyncSliceReady.fromTrusted;

  const factory AsyncSlice.failed({required AppFailure failure, T? staleData}) =
      AsyncSliceFailed.fromTrusted;

  static ZorphyBoundaryResult<AsyncSlice<T>> fromWire<T>(
    Map<String, Object?> raw,
    ZorphyBoundaryResult<T> Function(
      Map<String, Object?> raw, {
      ZorphyWireMode mode,
      int depth,
      int maxDepth,
    })
    decodeT, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'async_slice_idle':
          return AsyncSliceIdle.fromWire<T>(
            raw,
            decodeT,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AsyncSlice<T>>>(
            (value) => BoundaryOk<AsyncSlice<T>>(value),
            (error) => BoundaryErr<AsyncSlice<T>>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'async_slice_loading':
          return AsyncSliceLoading.fromWire<T>(
            raw,
            decodeT,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AsyncSlice<T>>>(
            (value) => BoundaryOk<AsyncSlice<T>>(value),
            (error) => BoundaryErr<AsyncSlice<T>>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'async_slice_ready':
          return AsyncSliceReady.fromWire<T>(
            raw,
            decodeT,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AsyncSlice<T>>>(
            (value) => BoundaryOk<AsyncSlice<T>>(value),
            (error) => BoundaryErr<AsyncSlice<T>>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'async_slice_failed':
          return AsyncSliceFailed.fromWire<T>(
            raw,
            decodeT,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<AsyncSlice<T>>>(
            (value) => BoundaryOk<AsyncSlice<T>>(value),
            (error) => BoundaryErr<AsyncSlice<T>>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<AsyncSlice<T>>(
      targetType: 'AsyncSlice',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: async_slice_idle, async_slice_loading, async_slice_ready, async_slice_failed)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({
    int depth = 0,
    int maxDepth = 64,
    Map<String, Object?> Function(T value, {int depth, int maxDepth})? encodeT,
  });
}

final class AsyncSliceIdle<T> extends AsyncSlice<T>
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const AsyncSliceIdle.fromTrusted();

  const AsyncSliceIdle();

  AsyncSliceIdleCopyWith<T> get copyWith => _AsyncSliceIdleCopyWith<T>(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AsyncSliceIdle;
  }

  @override
  int get hashCode => 'AsyncSliceIdle'.hashCode;

  @override
  String toString() => 'AsyncSliceIdle';

  static ZorphyBoundaryResult<AsyncSliceIdle<T>> fromWire<T>(
    Map<String, Object?> raw,
    ZorphyBoundaryResult<T> Function(
      Map<String, Object?> raw, {
      ZorphyWireMode mode,
      int depth,
      int maxDepth,
    })
    decodeT, {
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
      return BoundaryErr<AsyncSliceIdle<T>>(
        targetType: 'AsyncSliceIdle',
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
        if (!<String>{'kind'}.contains(key)) {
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
    if (violations.isNotEmpty) {
      return BoundaryErr<AsyncSliceIdle<T>>(
        targetType: 'AsyncSliceIdle',
        violations: violations,
      );
    }
    return BoundaryOk<AsyncSliceIdle<T>>(AsyncSliceIdle.fromTrusted());
  }

  Map<String, Object?> toWire({
    int depth = 0,
    int maxDepth = 64,
    Map<String, Object?> Function(T value, {int depth, int maxDepth})? encodeT,
  }) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AsyncSliceIdle',
      );
    }
    final map = <String, Object?>{'kind': 'async_slice_idle'};
    return map;
  }
}

abstract interface class AsyncSliceIdleCopyWith<T> {
  AsyncSliceIdle<T> call();
}

final class _AsyncSliceIdleCopyWith<T> implements AsyncSliceIdleCopyWith<T> {
  const _AsyncSliceIdleCopyWith(this._value);

  final AsyncSliceIdle<T> _value;

  @override
  AsyncSliceIdle<T> call() {
    _value;
    return AsyncSliceIdle<T>.fromTrusted();
  }
}

final class AsyncSliceLoading<T> extends AsyncSlice<T>
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const AsyncSliceLoading.fromTrusted();

  const AsyncSliceLoading();

  AsyncSliceLoadingCopyWith<T> get copyWith =>
      _AsyncSliceLoadingCopyWith<T>(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AsyncSliceLoading;
  }

  @override
  int get hashCode => 'AsyncSliceLoading'.hashCode;

  @override
  String toString() => 'AsyncSliceLoading';

  static ZorphyBoundaryResult<AsyncSliceLoading<T>> fromWire<T>(
    Map<String, Object?> raw,
    ZorphyBoundaryResult<T> Function(
      Map<String, Object?> raw, {
      ZorphyWireMode mode,
      int depth,
      int maxDepth,
    })
    decodeT, {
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
      return BoundaryErr<AsyncSliceLoading<T>>(
        targetType: 'AsyncSliceLoading',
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
        if (!<String>{'kind'}.contains(key)) {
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
    if (violations.isNotEmpty) {
      return BoundaryErr<AsyncSliceLoading<T>>(
        targetType: 'AsyncSliceLoading',
        violations: violations,
      );
    }
    return BoundaryOk<AsyncSliceLoading<T>>(AsyncSliceLoading.fromTrusted());
  }

  Map<String, Object?> toWire({
    int depth = 0,
    int maxDepth = 64,
    Map<String, Object?> Function(T value, {int depth, int maxDepth})? encodeT,
  }) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AsyncSliceLoading',
      );
    }
    final map = <String, Object?>{'kind': 'async_slice_loading'};
    return map;
  }
}

abstract interface class AsyncSliceLoadingCopyWith<T> {
  AsyncSliceLoading<T> call();
}

final class _AsyncSliceLoadingCopyWith<T>
    implements AsyncSliceLoadingCopyWith<T> {
  const _AsyncSliceLoadingCopyWith(this._value);

  final AsyncSliceLoading<T> _value;

  @override
  AsyncSliceLoading<T> call() {
    _value;
    return AsyncSliceLoading<T>.fromTrusted();
  }
}

final class AsyncSliceReady<T> extends AsyncSlice<T>
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const AsyncSliceReady({required this.data, this.isRefreshing = false});

  const AsyncSliceReady.fromTrusted({
    required this.data,
    this.isRefreshing = false,
  });

  final T data;

  final bool isRefreshing;

  AsyncSliceReadyCopyWith<T> get copyWith => _AsyncSliceReadyCopyWith<T>(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AsyncSliceReady &&
        ZorphyCollections.equals(this.data, other.data) &&
        this.isRefreshing == other.isRefreshing;
  }

  @override
  int get hashCode =>
      Object.hashAll([ZorphyCollections.hash(data), isRefreshing]);

  @override
  String toString() =>
      'AsyncSliceReady(data: ${data}, isRefreshing: ${isRefreshing})';

  static ZorphyBoundaryResult<AsyncSliceReady<T>> fromWire<T>(
    Map<String, Object?> raw,
    ZorphyBoundaryResult<T> Function(
      Map<String, Object?> raw, {
      ZorphyWireMode mode,
      int depth,
      int maxDepth,
    })
    decodeT, {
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
      return BoundaryErr<AsyncSliceReady<T>>(
        targetType: 'AsyncSliceReady',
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
        if (!<String>{'data', 'isRefreshing', 'kind'}.contains(key)) {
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
    final Object? raw_data = rawMap['data'];
    T? _data;
    final map_data = _boundaryObject(raw_data, '/data', violations);
    if (map_data != null) {
      decodeT(map_data, mode: mode, depth: depth + 1, maxDepth: maxDepth).fold(
        (value) {
          _data = value;
        },
        (error) =>
            violations.addAll(_boundaryPrefix(error.violations, '/data')),
      );
    }
    final Object? raw_isRefreshing = rawMap['isRefreshing'];
    bool? _isRefreshing;
    if (rawMap.containsKey('isRefreshing')) {
      _isRefreshing = _boundaryAs<bool>(
        raw_isRefreshing,
        '/isRefreshing',
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AsyncSliceReady<T>>(
        targetType: 'AsyncSliceReady',
        violations: violations,
      );
    }
    return BoundaryOk<AsyncSliceReady<T>>(
      AsyncSliceReady.fromTrusted(
        data: _data!,
        isRefreshing: rawMap.containsKey('isRefreshing')
            ? _isRefreshing!
            : _zorphyDefault_isRefreshing(),
      ),
    );
  }

  Map<String, Object?> toWire({
    int depth = 0,
    int maxDepth = 64,
    Map<String, Object?> Function(T value, {int depth, int maxDepth})? encodeT,
  }) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AsyncSliceReady',
      );
    }
    final map = <String, Object?>{'kind': 'async_slice_ready'};
    map['data'] = (() {
      final item = this.data;
      final encoder = encodeT;
      if (encoder != null)
        return encoder(item, depth: depth + 1, maxDepth: maxDepth);
      final Object? plain = item;
      if (plain is ZorphyBoundedWireEncodable)
        return plain.toWire(depth: depth + 1, maxDepth: maxDepth);
      return ((Object? v) {
        Object? encode(Object? e, int depth) {
          if (depth > maxDepth) {
            throw StateError(
              'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding a type parameter',
            );
          }
          if (e == null) return null;
          if (e is DateTime) return e.toIso8601String();
          if (e is Enum) return EnumName(e).name;
          if (e is BigInt || e is Uri) return e.toString();
          if (e is num || e is bool || e is String) return e;
          if (e is ZorphyPolymorphicBase)
            return e.toWire(depth: depth + 1, maxDepth: maxDepth);
          if (e is Iterable) return e.map((e) => encode(e, depth + 1)).toList();
          if (e is Map)
            return e.map((key, value) {
              if (key is! String)
                throw ArgumentError.value(
                  key,
                  "key",
                  "Unsupported wire map key type",
                );
              return MapEntry(key, encode(value, depth + 1));
            });
          throw ArgumentError.value(e, "value", "Unsupported wire value type");
        }

        return encode(v, depth);
      })(plain);
    })();
    map['isRefreshing'] = this.isRefreshing;
    return map;
  }

  static bool _zorphyDefault_isRefreshing() {
    return false;
  }
}

abstract interface class AsyncSliceReadyCopyWith<T> {
  AsyncSliceReady<T> call({T? data, bool? isRefreshing});
}

final class _AsyncSliceReadyCopyWith<T> implements AsyncSliceReadyCopyWith<T> {
  const _AsyncSliceReadyCopyWith(this._value);

  final AsyncSliceReady<T> _value;

  @override
  AsyncSliceReady<T> call({Object? data, Object? isRefreshing}) {
    _value;
    return AsyncSliceReady<T>.fromTrusted(
      data: data == null ? _value.data : data as T,
      isRefreshing: isRefreshing == null
          ? _value.isRefreshing
          : isRefreshing as bool,
    );
  }
}

final class AsyncSliceFailed<T> extends AsyncSlice<T>
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const AsyncSliceFailed({required this.failure, this.staleData});

  const AsyncSliceFailed.fromTrusted({required this.failure, this.staleData});

  final AppFailure failure;

  final T? staleData;

  AsyncSliceFailedCopyWith<T> get copyWith =>
      _AsyncSliceFailedCopyWith<T>(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AsyncSliceFailed &&
        this.failure == other.failure &&
        ZorphyCollections.equals(this.staleData, other.staleData);
  }

  @override
  int get hashCode =>
      Object.hashAll([failure, ZorphyCollections.hash(staleData)]);

  @override
  String toString() =>
      'AsyncSliceFailed(failure: ${failure}, staleData: ${staleData})';

  static ZorphyBoundaryResult<AsyncSliceFailed<T>> fromWire<T>(
    Map<String, Object?> raw,
    ZorphyBoundaryResult<T> Function(
      Map<String, Object?> raw, {
      ZorphyWireMode mode,
      int depth,
      int maxDepth,
    })
    decodeT, {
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
      return BoundaryErr<AsyncSliceFailed<T>>(
        targetType: 'AsyncSliceFailed',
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
        if (!<String>{'failure', 'staleData', 'kind'}.contains(key)) {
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
    final Object? raw_failure = rawMap['failure'];
    AppFailure? _failure;
    final map_failure = _boundaryObject(raw_failure, '/failure', violations);
    if (map_failure != null) {
      AppFailure.fromWire(
        map_failure,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _failure = value;
        },
        (error) =>
            violations.addAll(_boundaryPrefix(error.violations, '/failure')),
      );
    }
    final Object? raw_staleData = rawMap['staleData'];
    T? _staleData;
    if (raw_staleData != null) {
      final map_staleData = _boundaryObject(
        raw_staleData,
        '/staleData',
        violations,
      );
      if (map_staleData != null) {
        decodeT(
          map_staleData,
          mode: mode,
          depth: depth + 1,
          maxDepth: maxDepth,
        ).fold(
          (value) {
            _staleData = value;
          },
          (error) => violations.addAll(
            _boundaryPrefix(error.violations, '/staleData'),
          ),
        );
      }
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<AsyncSliceFailed<T>>(
        targetType: 'AsyncSliceFailed',
        violations: violations,
      );
    }
    return BoundaryOk<AsyncSliceFailed<T>>(
      AsyncSliceFailed.fromTrusted(failure: _failure!, staleData: _staleData),
    );
  }

  Map<String, Object?> toWire({
    int depth = 0,
    int maxDepth = 64,
    Map<String, Object?> Function(T value, {int depth, int maxDepth})? encodeT,
  }) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding AsyncSliceFailed',
      );
    }
    final map = <String, Object?>{'kind': 'async_slice_failed'};
    map['failure'] = this.failure.toWire(depth: depth + 1, maxDepth: maxDepth);
    final _staleData = this.staleData;
    if (_staleData != null) {
      map['staleData'] = (() {
        final item = _staleData;
        final encoder = encodeT;
        if (encoder != null)
          return encoder(item, depth: depth + 1, maxDepth: maxDepth);
        final Object? plain = item;
        if (plain is ZorphyBoundedWireEncodable)
          return plain.toWire(depth: depth + 1, maxDepth: maxDepth);
        return ((Object? v) {
          Object? encode(Object? e, int depth) {
            if (depth > maxDepth) {
              throw StateError(
                'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding a type parameter',
              );
            }
            if (e == null) return null;
            if (e is DateTime) return e.toIso8601String();
            if (e is Enum) return EnumName(e).name;
            if (e is BigInt || e is Uri) return e.toString();
            if (e is num || e is bool || e is String) return e;
            if (e is ZorphyPolymorphicBase)
              return e.toWire(depth: depth + 1, maxDepth: maxDepth);
            if (e is Iterable)
              return e.map((e) => encode(e, depth + 1)).toList();
            if (e is Map)
              return e.map((key, value) {
                if (key is! String)
                  throw ArgumentError.value(
                    key,
                    "key",
                    "Unsupported wire map key type",
                  );
                return MapEntry(key, encode(value, depth + 1));
              });
            throw ArgumentError.value(
              e,
              "value",
              "Unsupported wire value type",
            );
          }

          return encode(v, depth);
        })(plain);
      })();
    }
    return map;
  }
}

abstract interface class AsyncSliceFailedCopyWith<T> {
  AsyncSliceFailed<T> call({AppFailure? failure, T? staleData});
}

final class _AsyncSliceFailedCopyWith<T>
    implements AsyncSliceFailedCopyWith<T> {
  const _AsyncSliceFailedCopyWith(this._value);

  final AsyncSliceFailed<T> _value;

  @override
  AsyncSliceFailed<T> call({Object? failure, Object? staleData = _sentinel}) {
    _value;
    return AsyncSliceFailed<T>.fromTrusted(
      failure: failure == null ? _value.failure : failure as AppFailure,
      staleData: _zorphyCopyWithIdentical(staleData, _sentinel)
          ? _value.staleData
          : staleData as T?,
    );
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

extension AsyncSliceWhenE<T> on AsyncSlice<T> {
  TResult when<TResult>({
    required TResult Function(AsyncSliceIdle<T>) asyncSliceIdle,
    required TResult Function(AsyncSliceLoading<T>) asyncSliceLoading,
    required TResult Function(AsyncSliceReady<T>) asyncSliceReady,
    required TResult Function(AsyncSliceFailed<T>) asyncSliceFailed,
  }) {
    return switch (this) {
      AsyncSliceIdle<T> value => asyncSliceIdle(value),
      AsyncSliceLoading<T> value => asyncSliceLoading(value),
      AsyncSliceReady<T> value => asyncSliceReady(value),
      AsyncSliceFailed<T> value => asyncSliceFailed(value),
    };
  }

  TResult maybeWhen<TResult>({
    TResult Function(AsyncSliceIdle<T>)? asyncSliceIdle,
    TResult Function(AsyncSliceLoading<T>)? asyncSliceLoading,
    TResult Function(AsyncSliceReady<T>)? asyncSliceReady,
    TResult Function(AsyncSliceFailed<T>)? asyncSliceFailed,
    required TResult Function() orElse,
  }) {
    final self = this;
    if (self is AsyncSliceIdle<T>) {
      final callback = asyncSliceIdle;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AsyncSliceLoading<T>) {
      final callback = asyncSliceLoading;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AsyncSliceReady<T>) {
      final callback = asyncSliceReady;
      return callback == null ? orElse() : callback(self);
    }
    if (self is AsyncSliceFailed<T>) {
      final callback = asyncSliceFailed;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension AsyncSliceIdleMorphing<T> on AsyncSliceIdle<T> {
  AsyncSliceLoading<T> changeToAsyncSliceLoading() {
    return AsyncSliceLoading<T>.fromTrusted();
  }

  AsyncSliceReady<T> changeToAsyncSliceReady({
    required T data,
    required bool isRefreshing,
  }) {
    return AsyncSliceReady<T>.fromTrusted(
      data: data,
      isRefreshing: isRefreshing,
    );
  }

  AsyncSliceFailed<T> changeToAsyncSliceFailed({
    required AppFailure failure,
    T? staleData,
  }) {
    return AsyncSliceFailed<T>.fromTrusted(
      failure: failure,
      staleData: staleData,
    );
  }
}

extension AsyncSliceLoadingMorphing<T> on AsyncSliceLoading<T> {
  AsyncSliceIdle<T> changeToAsyncSliceIdle() {
    return AsyncSliceIdle<T>.fromTrusted();
  }

  AsyncSliceReady<T> changeToAsyncSliceReady({
    required T data,
    required bool isRefreshing,
  }) {
    return AsyncSliceReady<T>.fromTrusted(
      data: data,
      isRefreshing: isRefreshing,
    );
  }

  AsyncSliceFailed<T> changeToAsyncSliceFailed({
    required AppFailure failure,
    T? staleData,
  }) {
    return AsyncSliceFailed<T>.fromTrusted(
      failure: failure,
      staleData: staleData,
    );
  }
}

extension AsyncSliceReadyMorphing<T> on AsyncSliceReady<T> {
  AsyncSliceIdle<T> changeToAsyncSliceIdle() {
    return AsyncSliceIdle<T>.fromTrusted();
  }

  AsyncSliceLoading<T> changeToAsyncSliceLoading() {
    return AsyncSliceLoading<T>.fromTrusted();
  }

  AsyncSliceFailed<T> changeToAsyncSliceFailed({
    required AppFailure failure,
    T? staleData,
  }) {
    return AsyncSliceFailed<T>.fromTrusted(
      failure: failure,
      staleData: staleData,
    );
  }
}

extension AsyncSliceFailedMorphing<T> on AsyncSliceFailed<T> {
  AsyncSliceIdle<T> changeToAsyncSliceIdle() {
    return AsyncSliceIdle<T>.fromTrusted();
  }

  AsyncSliceLoading<T> changeToAsyncSliceLoading() {
    return AsyncSliceLoading<T>.fromTrusted();
  }

  AsyncSliceReady<T> changeToAsyncSliceReady({
    required T data,
    required bool isRefreshing,
  }) {
    return AsyncSliceReady<T>.fromTrusted(
      data: data,
      isRefreshing: isRefreshing,
    );
  }
}
