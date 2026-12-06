// dart format width=80
part of 'zfa_task_checkpoint.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaTaskCheckpoint implements ZorphyValueBase {
  const ZfaTaskCheckpoint.fromTrusted({
    required this.taskId,
    required this.sequence,
    required this.phase,
    this.data,
  });

  final String taskId;

  final int sequence;

  final String phase;

  final String? data;

  static const ZfaTaskCheckpointLenses lenses = ZfaTaskCheckpointLenses();

  ZfaTaskCheckpointCopyWith get copyWith => _ZfaTaskCheckpointCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaTaskCheckpoint &&
        this.taskId == other.taskId &&
        this.sequence == other.sequence &&
        this.phase == other.phase &&
        this.data == other.data;
  }

  @override
  int get hashCode => Object.hashAll([taskId, sequence, phase, data]);

  @override
  String toString() =>
      'ZfaTaskCheckpoint(taskId: ${taskId}, sequence: ${sequence}, phase: ${phase}, data: ${data})';

  static ZorphyBoundaryResult<ZfaTaskCheckpoint> fromWire(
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
      return BoundaryErr<ZfaTaskCheckpoint>(
        targetType: 'ZfaTaskCheckpoint',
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
        if (!<String>{'taskId', 'sequence', 'phase', 'data'}.contains(key)) {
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
    final Object? raw_taskId = rawMap['taskId'];
    final String? _taskId = _boundaryAs<String>(
      raw_taskId,
      '/taskId',
      violations,
    );
    final Object? raw_sequence = rawMap['sequence'];
    final int? _sequence = _boundaryAs<int>(
      raw_sequence,
      '/sequence',
      violations,
    );
    final Object? raw_phase = rawMap['phase'];
    final String? _phase = _boundaryAs<String>(raw_phase, '/phase', violations);
    final Object? raw_data = rawMap['data'];
    String? _data;
    if (raw_data != null) {
      _data = _boundaryAs<String>(raw_data, '/data', violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaTaskCheckpoint>(
        targetType: 'ZfaTaskCheckpoint',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaTaskCheckpoint>(
      ZfaTaskCheckpoint.fromTrusted(
        taskId: _taskId!,
        sequence: _sequence!,
        phase: _phase!,
        data: _data,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaTaskCheckpoint',
      );
    }
    final map = <String, Object?>{};
    map['taskId'] = this.taskId;
    map['sequence'] = this.sequence;
    map['phase'] = this.phase;
    final _data = this.data;
    if (_data != null) {
      map['data'] = _data;
    }
    return map;
  }

  static ZorphyBoundaryResult<ZfaTaskCheckpoint> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaTaskCheckpoint.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaTaskCheckpoint].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaTaskCheckpoint, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      '/taskId' => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: '/taskId',
        get: (root) => root.taskId,
        set: (root, value) => root.copyWith(taskId: value as String),
      ),
      '/sequence' => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: '/sequence',
        get: (root) => root.sequence,
        set: (root, value) => root.copyWith(sequence: value as int),
      ),
      '/phase' => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: '/phase',
        get: (root) => root.phase,
        set: (root, value) => root.copyWith(phase: value as String),
      ),
      '/data' => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: '/data',
        get: (root) => root.data,
        set: (root, value) => root.copyWith(data: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaTaskCheckpointCopyWith {
  ZfaTaskCheckpoint call({
    String? taskId,
    int? sequence,
    String? phase,
    String? data,
  });
}

final class _ZfaTaskCheckpointCopyWith implements ZfaTaskCheckpointCopyWith {
  const _ZfaTaskCheckpointCopyWith(this._value);

  final ZfaTaskCheckpoint _value;

  @override
  ZfaTaskCheckpoint call({
    Object? taskId,
    Object? sequence,
    Object? phase,
    Object? data = _sentinel,
  }) {
    _value;
    return ZfaTaskCheckpoint.fromTrusted(
      taskId: taskId == null ? _value.taskId : taskId as String,
      sequence: sequence == null ? _value.sequence : sequence as int,
      phase: phase == null ? _value.phase : phase as String,
      data: _zorphyCopyWithIdentical(data, _sentinel)
          ? _value.data
          : data as String?,
    );
  }
}

class ZfaTaskCheckpointMockData {
  ZfaTaskCheckpointMockData._();

  static ZfaTaskCheckpoint single({int seed = 0}) {
    return ZfaTaskCheckpoint.fromTrusted(
      taskId: 'taskid-${seed}',
      sequence: seed % 97 + 337,
      phase: 'phase-${seed}',
      data: 'data-${seed}',
    );
  }

  static List<ZfaTaskCheckpoint> list({int count = 10}) {
    return List<ZfaTaskCheckpoint>.generate(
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

/// Typed lenses over [ZfaTaskCheckpoint] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaTaskCheckpoint.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaTaskCheckpointLenses {
  const ZfaTaskCheckpointLenses();

  ZorphyLens<ZfaTaskCheckpoint, String> get taskId =>
      const ZorphyLens<ZfaTaskCheckpoint, String>(
        path: '/taskId',
        get: _getTaskId,
        set: _setTaskId,
      );

  static String _getTaskId(ZfaTaskCheckpoint root) => root.taskId;

  static ZfaTaskCheckpoint _setTaskId(ZfaTaskCheckpoint root, String value) =>
      root.copyWith(taskId: value);

  ZorphyLens<ZfaTaskCheckpoint, int> get sequence =>
      const ZorphyLens<ZfaTaskCheckpoint, int>(
        path: '/sequence',
        get: _getSequence,
        set: _setSequence,
      );

  static int _getSequence(ZfaTaskCheckpoint root) => root.sequence;

  static ZfaTaskCheckpoint _setSequence(ZfaTaskCheckpoint root, int value) =>
      root.copyWith(sequence: value);

  ZorphyLens<ZfaTaskCheckpoint, String> get phase =>
      const ZorphyLens<ZfaTaskCheckpoint, String>(
        path: '/phase',
        get: _getPhase,
        set: _setPhase,
      );

  static String _getPhase(ZfaTaskCheckpoint root) => root.phase;

  static ZfaTaskCheckpoint _setPhase(ZfaTaskCheckpoint root, String value) =>
      root.copyWith(phase: value);

  ZorphyLens<ZfaTaskCheckpoint, String?> get data =>
      const ZorphyLens<ZfaTaskCheckpoint, String?>(
        path: '/data',
        get: _getData,
        set: _setData,
      );

  static String? _getData(ZfaTaskCheckpoint root) => root.data;

  static ZfaTaskCheckpoint _setData(ZfaTaskCheckpoint root, String? value) =>
      root.copyWith(data: value);
}

/// Typed field descriptors over [ZfaTaskCheckpoint] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaTaskCheckpointFields.all`.
abstract final class ZfaTaskCheckpointFields {
  static const ZorphyField<ZfaTaskCheckpoint, String> taskId =
      ZorphyField<ZfaTaskCheckpoint, String>(
        name: 'taskId',
        jsonKey: 'taskId',
        pointer: '/taskId',
        get: _getTaskId,
        set: _setTaskId,
      );

  static const ZorphyField<ZfaTaskCheckpoint, int> sequence =
      ZorphyField<ZfaTaskCheckpoint, int>(
        name: 'sequence',
        jsonKey: 'sequence',
        pointer: '/sequence',
        get: _getSequence,
        set: _setSequence,
      );

  static const ZorphyField<ZfaTaskCheckpoint, String> phase =
      ZorphyField<ZfaTaskCheckpoint, String>(
        name: 'phase',
        jsonKey: 'phase',
        pointer: '/phase',
        get: _getPhase,
        set: _setPhase,
      );

  static const ZorphyField<ZfaTaskCheckpoint, String?> data =
      ZorphyField<ZfaTaskCheckpoint, String?>(
        name: 'data',
        jsonKey: 'data',
        pointer: '/data',
        get: _getData,
        set: _setData,
      );

  static final List<ZorphyField<ZfaTaskCheckpoint, Object?>> all =
      List.unmodifiable([
        taskId.asObject,
        sequence.asObject,
        phase.asObject,
        data.asObject,
      ]);

  static String _getTaskId(ZfaTaskCheckpoint root) => root.taskId;

  static ZfaTaskCheckpoint _setTaskId(ZfaTaskCheckpoint root, String value) =>
      root.copyWith(taskId: value);

  static int _getSequence(ZfaTaskCheckpoint root) => root.sequence;

  static ZfaTaskCheckpoint _setSequence(ZfaTaskCheckpoint root, int value) =>
      root.copyWith(sequence: value);

  static String _getPhase(ZfaTaskCheckpoint root) => root.phase;

  static ZfaTaskCheckpoint _setPhase(ZfaTaskCheckpoint root, String value) =>
      root.copyWith(phase: value);

  static String? _getData(ZfaTaskCheckpoint root) => root.data;

  static ZfaTaskCheckpoint _setData(ZfaTaskCheckpoint root, String? value) =>
      root.copyWith(data: value);
}
