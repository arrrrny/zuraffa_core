// dart format width=80
part of 'zfa_task_record.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class ZfaTaskRecord implements ZorphyValueBase {
  const ZfaTaskRecord.fromTrusted({
    required this.taskId,
    required this.kind,
    required this.payload,
    required this.status,
    required this.attempt,
  });

  final String taskId;

  final String kind;

  final String payload;

  final ZfaTaskStatus status;

  final int attempt;

  static const ZfaTaskRecordLenses lenses = ZfaTaskRecordLenses();

  ZfaTaskRecordCopyWith get copyWith => _ZfaTaskRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaTaskRecord &&
        this.taskId == other.taskId &&
        this.kind == other.kind &&
        this.payload == other.payload &&
        this.status == other.status &&
        this.attempt == other.attempt;
  }

  @override
  int get hashCode => Object.hashAll([taskId, kind, payload, status, attempt]);

  @override
  String toString() =>
      'ZfaTaskRecord(taskId: ${taskId}, kind: ${kind}, payload: ${payload}, status: ${status}, attempt: ${attempt})';

  static ZorphyBoundaryResult<ZfaTaskRecord> fromWire(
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
      return BoundaryErr<ZfaTaskRecord>(
        targetType: 'ZfaTaskRecord',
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
          'taskId',
          'kind',
          'payload',
          'status',
          'attempt',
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
    final Object? raw_taskId = rawMap['taskId'];
    final String? _taskId = _boundaryAs<String>(
      raw_taskId,
      '/taskId',
      violations,
    );
    final Object? raw_kind = rawMap['kind'];
    final String? _kind = _boundaryAs<String>(raw_kind, '/kind', violations);
    final Object? raw_payload = rawMap['payload'];
    final String? _payload = _boundaryAs<String>(
      raw_payload,
      '/payload',
      violations,
    );
    final Object? raw_status = rawMap['status'];
    final ZfaTaskStatus? _status = ZorphyPatchWire.enumByName<ZfaTaskStatus>(
      ZfaTaskStatus.values,
      raw_status,
      '/status',
      violations,
    );
    final Object? raw_attempt = rawMap['attempt'];
    final int? _attempt = _boundaryAs<int>(raw_attempt, '/attempt', violations);
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaTaskRecord>(
        targetType: 'ZfaTaskRecord',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaTaskRecord>(
      ZfaTaskRecord.fromTrusted(
        taskId: _taskId!,
        kind: _kind!,
        payload: _payload!,
        status: _status!,
        attempt: _attempt!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaTaskRecord',
      );
    }
    final map = <String, Object?>{};
    map['taskId'] = this.taskId;
    map['kind'] = this.kind;
    map['payload'] = this.payload;
    map['status'] = this.status.name;
    map['attempt'] = this.attempt;
    return map;
  }

  static ZorphyBoundaryResult<ZfaTaskRecord> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaTaskRecord.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaTaskRecord].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaTaskRecord, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      '/taskId' => ZorphyLens<ZfaTaskRecord, Object?>(
        path: '/taskId',
        get: (root) => root.taskId,
        set: (root, value) => root.copyWith(taskId: value as String),
      ),
      '/kind' => ZorphyLens<ZfaTaskRecord, Object?>(
        path: '/kind',
        get: (root) => root.kind,
        set: (root, value) => root.copyWith(kind: value as String),
      ),
      '/payload' => ZorphyLens<ZfaTaskRecord, Object?>(
        path: '/payload',
        get: (root) => root.payload,
        set: (root, value) => root.copyWith(payload: value as String),
      ),
      '/status' => ZorphyLens<ZfaTaskRecord, Object?>(
        path: '/status',
        get: (root) => root.status,
        set: (root, value) => root.copyWith(status: value as ZfaTaskStatus),
      ),
      '/attempt' => ZorphyLens<ZfaTaskRecord, Object?>(
        path: '/attempt',
        get: (root) => root.attempt,
        set: (root, value) => root.copyWith(attempt: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaTaskRecordCopyWith {
  ZfaTaskRecord call({
    String? taskId,
    String? kind,
    String? payload,
    ZfaTaskStatus? status,
    int? attempt,
  });
}

final class _ZfaTaskRecordCopyWith implements ZfaTaskRecordCopyWith {
  const _ZfaTaskRecordCopyWith(this._value);

  final ZfaTaskRecord _value;

  @override
  ZfaTaskRecord call({
    Object? taskId,
    Object? kind,
    Object? payload,
    Object? status,
    Object? attempt,
  }) {
    _value;
    return ZfaTaskRecord.fromTrusted(
      taskId: taskId == null ? _value.taskId : taskId as String,
      kind: kind == null ? _value.kind : kind as String,
      payload: payload == null ? _value.payload : payload as String,
      status: status == null ? _value.status : status as ZfaTaskStatus,
      attempt: attempt == null ? _value.attempt : attempt as int,
    );
  }
}

class ZfaTaskRecordMockData {
  ZfaTaskRecordMockData._();

  static ZfaTaskRecord single({int seed = 0}) {
    return ZfaTaskRecord.fromTrusted(
      taskId: 'taskid-${seed}',
      kind: 'kind-${seed}',
      payload: 'payload-${seed}',
      status: ZfaTaskStatus.values[seed % ZfaTaskStatus.values.length],
      attempt: seed % 97 + 237,
    );
  }

  static List<ZfaTaskRecord> list({int count = 10}) {
    return List<ZfaTaskRecord>.generate(count, (index) => single(seed: index));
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

/// Typed lenses over [ZfaTaskRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaTaskRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaTaskRecordLenses {
  const ZfaTaskRecordLenses();

  ZorphyLens<ZfaTaskRecord, String> get taskId =>
      const ZorphyLens<ZfaTaskRecord, String>(
        path: '/taskId',
        get: _getTaskId,
        set: _setTaskId,
      );

  static String _getTaskId(ZfaTaskRecord root) => root.taskId;

  static ZfaTaskRecord _setTaskId(ZfaTaskRecord root, String value) =>
      root.copyWith(taskId: value);

  ZorphyLens<ZfaTaskRecord, String> get kind =>
      const ZorphyLens<ZfaTaskRecord, String>(
        path: '/kind',
        get: _getKind,
        set: _setKind,
      );

  static String _getKind(ZfaTaskRecord root) => root.kind;

  static ZfaTaskRecord _setKind(ZfaTaskRecord root, String value) =>
      root.copyWith(kind: value);

  ZorphyLens<ZfaTaskRecord, String> get payload =>
      const ZorphyLens<ZfaTaskRecord, String>(
        path: '/payload',
        get: _getPayload,
        set: _setPayload,
      );

  static String _getPayload(ZfaTaskRecord root) => root.payload;

  static ZfaTaskRecord _setPayload(ZfaTaskRecord root, String value) =>
      root.copyWith(payload: value);

  ZorphyLens<ZfaTaskRecord, ZfaTaskStatus> get status =>
      const ZorphyLens<ZfaTaskRecord, ZfaTaskStatus>(
        path: '/status',
        get: _getStatus,
        set: _setStatus,
      );

  static ZfaTaskStatus _getStatus(ZfaTaskRecord root) => root.status;

  static ZfaTaskRecord _setStatus(ZfaTaskRecord root, ZfaTaskStatus value) =>
      root.copyWith(status: value);

  ZorphyLens<ZfaTaskRecord, int> get attempt =>
      const ZorphyLens<ZfaTaskRecord, int>(
        path: '/attempt',
        get: _getAttempt,
        set: _setAttempt,
      );

  static int _getAttempt(ZfaTaskRecord root) => root.attempt;

  static ZfaTaskRecord _setAttempt(ZfaTaskRecord root, int value) =>
      root.copyWith(attempt: value);
}

/// Typed field descriptors over [ZfaTaskRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaTaskRecordFields.all`.
abstract final class ZfaTaskRecordFields {
  static const ZorphyField<ZfaTaskRecord, String> taskId =
      ZorphyField<ZfaTaskRecord, String>(
        name: 'taskId',
        jsonKey: 'taskId',
        pointer: '/taskId',
        get: _getTaskId,
        set: _setTaskId,
      );

  static const ZorphyField<ZfaTaskRecord, String> kind =
      ZorphyField<ZfaTaskRecord, String>(
        name: 'kind',
        jsonKey: 'kind',
        pointer: '/kind',
        get: _getKind,
        set: _setKind,
      );

  static const ZorphyField<ZfaTaskRecord, String> payload =
      ZorphyField<ZfaTaskRecord, String>(
        name: 'payload',
        jsonKey: 'payload',
        pointer: '/payload',
        get: _getPayload,
        set: _setPayload,
      );

  static const ZorphyField<ZfaTaskRecord, ZfaTaskStatus> status =
      ZorphyField<ZfaTaskRecord, ZfaTaskStatus>(
        name: 'status',
        jsonKey: 'status',
        pointer: '/status',
        get: _getStatus,
        set: _setStatus,
      );

  static const ZorphyField<ZfaTaskRecord, int> attempt =
      ZorphyField<ZfaTaskRecord, int>(
        name: 'attempt',
        jsonKey: 'attempt',
        pointer: '/attempt',
        get: _getAttempt,
        set: _setAttempt,
      );

  static final List<ZorphyField<ZfaTaskRecord, Object?>> all =
      List.unmodifiable([
        taskId.asObject,
        kind.asObject,
        payload.asObject,
        status.asObject,
        attempt.asObject,
      ]);

  static String _getTaskId(ZfaTaskRecord root) => root.taskId;

  static ZfaTaskRecord _setTaskId(ZfaTaskRecord root, String value) =>
      root.copyWith(taskId: value);

  static String _getKind(ZfaTaskRecord root) => root.kind;

  static ZfaTaskRecord _setKind(ZfaTaskRecord root, String value) =>
      root.copyWith(kind: value);

  static String _getPayload(ZfaTaskRecord root) => root.payload;

  static ZfaTaskRecord _setPayload(ZfaTaskRecord root, String value) =>
      root.copyWith(payload: value);

  static ZfaTaskStatus _getStatus(ZfaTaskRecord root) => root.status;

  static ZfaTaskRecord _setStatus(ZfaTaskRecord root, ZfaTaskStatus value) =>
      root.copyWith(status: value);

  static int _getAttempt(ZfaTaskRecord root) => root.attempt;

  static ZfaTaskRecord _setAttempt(ZfaTaskRecord root, int value) =>
      root.copyWith(attempt: value);
}
