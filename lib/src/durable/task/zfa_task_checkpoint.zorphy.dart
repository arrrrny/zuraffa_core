// dart format width=80
part of 'zfa_task_checkpoint.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaTaskRecord
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaTaskRecord({
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.status,
    required this.initialWireInput,
    required this.ownerId,
    required this.leaseExpiresAtMillis,
    this.parentId,
    this.childKey,
    this.attemptCount = 0,
    this.nextAttemptAtMillis,
    this.lastFailure,
    this.createdAtMillis = 0,
    this.updatedAtMillis = 0,
  });

  ZfaTaskRecord.fromTrusted({
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.status,
    required Map<String, Object?> initialWireInput,
    required this.ownerId,
    required this.leaseExpiresAtMillis,
    this.parentId,
    this.childKey,
    this.attemptCount = 0,
    this.nextAttemptAtMillis,
    Map<String, Object?>? lastFailure,
    this.createdAtMillis = 0,
    this.updatedAtMillis = 0,
  }) : initialWireInput = Map<String, Object?>.unmodifiable(initialWireInput),
       lastFailure = lastFailure == null
           ? null
           : Map<String, Object?>.unmodifiable(lastFailure);

  final String taskId;

  final String taskName;

  final int taskVersion;

  final ZfaTaskStatus status;

  final Map<String, Object?> initialWireInput;

  final String ownerId;

  final int leaseExpiresAtMillis;

  final String? parentId;

  final String? childKey;

  final int attemptCount;

  final int? nextAttemptAtMillis;

  final Map<String, Object?>? lastFailure;

  final int createdAtMillis;

  final int updatedAtMillis;

  static const ZfaTaskRecordLenses lenses = ZfaTaskRecordLenses();

  static const ZorphyValueDescriptor<ZfaTaskRecord> descriptor =
      _ZfaTaskRecordDescriptor._();

  static const String taskIdPointer = '/taskId';

  static const String taskNamePointer = '/taskName';

  static const String taskVersionPointer = '/taskVersion';

  static const String statusPointer = '/status';

  static const String initialWireInputPointer = '/initialWireInput';

  static const String ownerIdPointer = '/ownerId';

  static const String leaseExpiresAtMillisPointer = '/leaseExpiresAtMillis';

  static const String parentIdPointer = '/parentId';

  static const String childKeyPointer = '/childKey';

  static const String attemptCountPointer = '/attemptCount';

  static const String nextAttemptAtMillisPointer = '/nextAttemptAtMillis';

  static const String lastFailurePointer = '/lastFailure';

  static const String createdAtMillisPointer = '/createdAtMillis';

  static const String updatedAtMillisPointer = '/updatedAtMillis';

  ZfaTaskRecordCopyWith get copyWith => _ZfaTaskRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaTaskRecord &&
        this.taskId == other.taskId &&
        this.taskName == other.taskName &&
        this.taskVersion == other.taskVersion &&
        this.status == other.status &&
        ZorphyCollections.equals(
          this.initialWireInput,
          other.initialWireInput,
        ) &&
        this.ownerId == other.ownerId &&
        this.leaseExpiresAtMillis == other.leaseExpiresAtMillis &&
        this.parentId == other.parentId &&
        this.childKey == other.childKey &&
        this.attemptCount == other.attemptCount &&
        this.nextAttemptAtMillis == other.nextAttemptAtMillis &&
        ZorphyCollections.equals(this.lastFailure, other.lastFailure) &&
        this.createdAtMillis == other.createdAtMillis &&
        this.updatedAtMillis == other.updatedAtMillis;
  }

  @override
  int get hashCode => Object.hashAll([
    taskId,
    taskName,
    taskVersion,
    status,
    ZorphyCollections.hash(initialWireInput),
    ownerId,
    leaseExpiresAtMillis,
    parentId,
    childKey,
    attemptCount,
    nextAttemptAtMillis,
    ZorphyCollections.hash(lastFailure),
    createdAtMillis,
    updatedAtMillis,
  ]);

  @override
  String toString() =>
      'ZfaTaskRecord(taskId: ${taskId}, taskName: ${taskName}, taskVersion: ${taskVersion}, status: ${status}, initialWireInput: ${initialWireInput}, ownerId: ${ownerId}, leaseExpiresAtMillis: ${leaseExpiresAtMillis}, parentId: ${parentId}, childKey: ${childKey}, attemptCount: ${attemptCount}, nextAttemptAtMillis: ${nextAttemptAtMillis}, lastFailure: ${lastFailure}, createdAtMillis: ${createdAtMillis}, updatedAtMillis: ${updatedAtMillis})';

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
          'taskName',
          'taskVersion',
          'status',
          'initialWireInput',
          'ownerId',
          'leaseExpiresAtMillis',
          'parentId',
          'childKey',
          'attemptCount',
          'nextAttemptAtMillis',
          'lastFailure',
          'createdAtMillis',
          'updatedAtMillis',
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
      taskIdPointer,
      violations,
    );
    final Object? raw_taskName = rawMap['taskName'];
    final String? _taskName = _boundaryAs<String>(
      raw_taskName,
      taskNamePointer,
      violations,
    );
    final Object? raw_taskVersion = rawMap['taskVersion'];
    final int? _taskVersion = _boundaryAs<int>(
      raw_taskVersion,
      taskVersionPointer,
      violations,
    );
    final Object? raw_status = rawMap['status'];
    final ZfaTaskStatus? _status = ZorphyPatchWire.enumByName<ZfaTaskStatus>(
      ZfaTaskStatus.values,
      raw_status,
      statusPointer,
      violations,
    );
    final Object? raw_initialWireInput = rawMap['initialWireInput'];
    Map<String, Object?>? _initialWireInput;
    final map_initialWireInput = _boundaryObject(
      raw_initialWireInput,
      initialWireInputPointer,
      violations,
    );
    if (map_initialWireInput != null) {
      final decoded_initialWireInput = <String, Object?>{};
      for (final entry in map_initialWireInput.entries) {
        final path_initialWireInput =
            initialWireInputPointer +
            '/' +
            ZorphyPatchWire.pointerToken(entry.key);
        if (map_initialWireInput[entry.key] == null) {
          decoded_initialWireInput[entry.key] = null;
        } else {
          final element_initialWireInput = _boundaryAs<Object?>(
            map_initialWireInput[entry.key],
            path_initialWireInput,
            violations,
          );
          if (element_initialWireInput != null) {
            decoded_initialWireInput[entry.key] = element_initialWireInput;
          }
        }
      }
      _initialWireInput = decoded_initialWireInput;
    }
    final Object? raw_ownerId = rawMap['ownerId'];
    final String? _ownerId = _boundaryAs<String>(
      raw_ownerId,
      ownerIdPointer,
      violations,
    );
    final Object? raw_leaseExpiresAtMillis = rawMap['leaseExpiresAtMillis'];
    final int? _leaseExpiresAtMillis = _boundaryAs<int>(
      raw_leaseExpiresAtMillis,
      leaseExpiresAtMillisPointer,
      violations,
    );
    final Object? raw_parentId = rawMap['parentId'];
    String? _parentId;
    if (raw_parentId != null) {
      _parentId = _boundaryAs<String>(
        raw_parentId,
        parentIdPointer,
        violations,
      );
    }
    final Object? raw_childKey = rawMap['childKey'];
    String? _childKey;
    if (raw_childKey != null) {
      _childKey = _boundaryAs<String>(
        raw_childKey,
        childKeyPointer,
        violations,
      );
    }
    final Object? raw_attemptCount = rawMap['attemptCount'];
    int? _attemptCount;
    if (rawMap.containsKey('attemptCount')) {
      _attemptCount = _boundaryAs<int>(
        raw_attemptCount,
        attemptCountPointer,
        violations,
      );
    }
    final Object? raw_nextAttemptAtMillis = rawMap['nextAttemptAtMillis'];
    int? _nextAttemptAtMillis;
    if (raw_nextAttemptAtMillis != null) {
      _nextAttemptAtMillis = _boundaryAs<int>(
        raw_nextAttemptAtMillis,
        nextAttemptAtMillisPointer,
        violations,
      );
    }
    final Object? raw_lastFailure = rawMap['lastFailure'];
    Map<String, Object?>? _lastFailure;
    if (raw_lastFailure != null) {
      final map_lastFailure = _boundaryObject(
        raw_lastFailure,
        lastFailurePointer,
        violations,
      );
      if (map_lastFailure != null) {
        final decoded_lastFailure = <String, Object?>{};
        for (final entry in map_lastFailure.entries) {
          final path_lastFailure =
              lastFailurePointer +
              '/' +
              ZorphyPatchWire.pointerToken(entry.key);
          if (map_lastFailure[entry.key] == null) {
            decoded_lastFailure[entry.key] = null;
          } else {
            final element_lastFailure = _boundaryAs<Object?>(
              map_lastFailure[entry.key],
              path_lastFailure,
              violations,
            );
            if (element_lastFailure != null) {
              decoded_lastFailure[entry.key] = element_lastFailure;
            }
          }
        }
        _lastFailure = decoded_lastFailure;
      }
    }
    final Object? raw_createdAtMillis = rawMap['createdAtMillis'];
    int? _createdAtMillis;
    if (rawMap.containsKey('createdAtMillis')) {
      _createdAtMillis = _boundaryAs<int>(
        raw_createdAtMillis,
        createdAtMillisPointer,
        violations,
      );
    }
    final Object? raw_updatedAtMillis = rawMap['updatedAtMillis'];
    int? _updatedAtMillis;
    if (rawMap.containsKey('updatedAtMillis')) {
      _updatedAtMillis = _boundaryAs<int>(
        raw_updatedAtMillis,
        updatedAtMillisPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaTaskRecord>(
        targetType: 'ZfaTaskRecord',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaTaskRecord>(
      ZfaTaskRecord.fromTrusted(
        taskId: _taskId!,
        taskName: _taskName!,
        taskVersion: _taskVersion!,
        status: _status!,
        initialWireInput: _initialWireInput!,
        ownerId: _ownerId!,
        leaseExpiresAtMillis: _leaseExpiresAtMillis!,
        parentId: _parentId,
        childKey: _childKey,
        attemptCount: rawMap.containsKey('attemptCount')
            ? _attemptCount!
            : _zorphyDefault_attemptCount(),
        nextAttemptAtMillis: _nextAttemptAtMillis,
        lastFailure: _lastFailure,
        createdAtMillis: rawMap.containsKey('createdAtMillis')
            ? _createdAtMillis!
            : _zorphyDefault_createdAtMillis(),
        updatedAtMillis: rawMap.containsKey('updatedAtMillis')
            ? _updatedAtMillis!
            : _zorphyDefault_updatedAtMillis(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaTaskRecord',
      );
    }
    final map = <String, Object?>{};
    map['taskId'] = this.taskId;
    map['taskName'] = this.taskName;
    map['taskVersion'] = this.taskVersion;
    map['status'] = EnumName(this.status).name;
    map['initialWireInput'] = this.initialWireInput;
    map['ownerId'] = this.ownerId;
    map['leaseExpiresAtMillis'] = this.leaseExpiresAtMillis;
    final _parentId = this.parentId;
    if (_parentId != null) {
      map['parentId'] = _parentId;
    }
    final _childKey = this.childKey;
    if (_childKey != null) {
      map['childKey'] = _childKey;
    }
    map['attemptCount'] = this.attemptCount;
    final _nextAttemptAtMillis = this.nextAttemptAtMillis;
    if (_nextAttemptAtMillis != null) {
      map['nextAttemptAtMillis'] = _nextAttemptAtMillis;
    }
    final _lastFailure = this.lastFailure;
    if (_lastFailure != null) {
      map['lastFailure'] = _lastFailure;
    }
    map['createdAtMillis'] = this.createdAtMillis;
    map['updatedAtMillis'] = this.updatedAtMillis;
    return map;
  }

  static int _zorphyDefault_attemptCount() {
    return 0;
  }

  static int _zorphyDefault_createdAtMillis() {
    return 0;
  }

  static int _zorphyDefault_updatedAtMillis() {
    return 0;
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
      taskIdPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: taskIdPointer,
        get: (root) => root.taskId,
        set: (root, value) => root.copyWith(taskId: value as String),
      ),
      taskNamePointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: taskNamePointer,
        get: (root) => root.taskName,
        set: (root, value) => root.copyWith(taskName: value as String),
      ),
      taskVersionPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: taskVersionPointer,
        get: (root) => root.taskVersion,
        set: (root, value) => root.copyWith(taskVersion: value as int),
      ),
      statusPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: statusPointer,
        get: (root) => root.status,
        set: (root, value) => root.copyWith(status: value as ZfaTaskStatus),
      ),
      initialWireInputPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: initialWireInputPointer,
        get: (root) => root.initialWireInput,
        set: (root, value) =>
            root.copyWith(initialWireInput: value as Map<String, Object?>),
      ),
      ownerIdPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: ownerIdPointer,
        get: (root) => root.ownerId,
        set: (root, value) => root.copyWith(ownerId: value as String),
      ),
      leaseExpiresAtMillisPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: leaseExpiresAtMillisPointer,
        get: (root) => root.leaseExpiresAtMillis,
        set: (root, value) => root.copyWith(leaseExpiresAtMillis: value as int),
      ),
      parentIdPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: parentIdPointer,
        get: (root) => root.parentId,
        set: (root, value) => root.copyWith(parentId: value as String?),
      ),
      childKeyPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: childKeyPointer,
        get: (root) => root.childKey,
        set: (root, value) => root.copyWith(childKey: value as String?),
      ),
      attemptCountPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: attemptCountPointer,
        get: (root) => root.attemptCount,
        set: (root, value) => root.copyWith(attemptCount: value as int),
      ),
      nextAttemptAtMillisPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: nextAttemptAtMillisPointer,
        get: (root) => root.nextAttemptAtMillis,
        set: (root, value) => root.copyWith(nextAttemptAtMillis: value as int?),
      ),
      lastFailurePointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: lastFailurePointer,
        get: (root) => root.lastFailure,
        set: (root, value) =>
            root.copyWith(lastFailure: value as Map<String, Object?>?),
      ),
      createdAtMillisPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: createdAtMillisPointer,
        get: (root) => root.createdAtMillis,
        set: (root, value) => root.copyWith(createdAtMillis: value as int),
      ),
      updatedAtMillisPointer => ZorphyLens<ZfaTaskRecord, Object?>(
        path: updatedAtMillisPointer,
        get: (root) => root.updatedAtMillis,
        set: (root, value) => root.copyWith(updatedAtMillis: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaTaskRecordCopyWith {
  ZfaTaskRecord call({
    String? taskId,
    String? taskName,
    int? taskVersion,
    ZfaTaskStatus? status,
    Map<String, Object?>? initialWireInput,
    String? ownerId,
    int? leaseExpiresAtMillis,
    Object? parentId = _sentinel,
    Object? childKey = _sentinel,
    int? attemptCount,
    Object? nextAttemptAtMillis = _sentinel,
    Object? lastFailure = _sentinel,
    int? createdAtMillis,
    int? updatedAtMillis,
  });
}

final class _ZfaTaskRecordCopyWith implements ZfaTaskRecordCopyWith {
  const _ZfaTaskRecordCopyWith(this._value);

  final ZfaTaskRecord _value;

  @override
  ZfaTaskRecord call({
    Object? taskId,
    Object? taskName,
    Object? taskVersion,
    Object? status,
    Object? initialWireInput,
    Object? ownerId,
    Object? leaseExpiresAtMillis,
    Object? parentId = _sentinel,
    Object? childKey = _sentinel,
    Object? attemptCount,
    Object? nextAttemptAtMillis = _sentinel,
    Object? lastFailure = _sentinel,
    Object? createdAtMillis,
    Object? updatedAtMillis,
  }) {
    _value;
    return ZfaTaskRecord.fromTrusted(
      taskId: taskId == null ? _value.taskId : taskId as String,
      taskName: taskName == null ? _value.taskName : taskName as String,
      taskVersion: taskVersion == null
          ? _value.taskVersion
          : taskVersion as int,
      status: status == null ? _value.status : status as ZfaTaskStatus,
      initialWireInput: initialWireInput == null
          ? _value.initialWireInput
          : initialWireInput as Map<String, Object?>,
      ownerId: ownerId == null ? _value.ownerId : ownerId as String,
      leaseExpiresAtMillis: leaseExpiresAtMillis == null
          ? _value.leaseExpiresAtMillis
          : leaseExpiresAtMillis as int,
      parentId: _zorphyCopyWithIdentical(parentId, _sentinel)
          ? _value.parentId
          : parentId as String?,
      childKey: _zorphyCopyWithIdentical(childKey, _sentinel)
          ? _value.childKey
          : childKey as String?,
      attemptCount: attemptCount == null
          ? _value.attemptCount
          : attemptCount as int,
      nextAttemptAtMillis:
          _zorphyCopyWithIdentical(nextAttemptAtMillis, _sentinel)
          ? _value.nextAttemptAtMillis
          : nextAttemptAtMillis as int?,
      lastFailure: _zorphyCopyWithIdentical(lastFailure, _sentinel)
          ? _value.lastFailure
          : lastFailure as Map<String, Object?>?,
      createdAtMillis: createdAtMillis == null
          ? _value.createdAtMillis
          : createdAtMillis as int,
      updatedAtMillis: updatedAtMillis == null
          ? _value.updatedAtMillis
          : updatedAtMillis as int,
    );
  }
}

class ZfaTaskRecordMockData {
  ZfaTaskRecordMockData._();

  static ZfaTaskRecord single({int seed = 0, int depth = 0}) {
    return ZfaTaskRecord.fromTrusted(
      taskId: 'taskid-${seed}',
      taskName: 'taskname-${seed}',
      taskVersion: seed % 97 + 227,
      status: ZfaTaskStatus.values[seed % ZfaTaskStatus.values.length],
      initialWireInput: {},
      ownerId: 'ownerid-${seed}',
      leaseExpiresAtMillis: seed % 97 + 427,
      parentId: 'parentid-${seed}',
      childKey: 'childkey-${seed}',
      attemptCount: seed % 97 + 458,
      nextAttemptAtMillis: seed % 97 + 931,
      lastFailure: {},
      createdAtMillis: seed % 97 + 537,
      updatedAtMillis: seed % 97 + 372,
    );
  }

  static ZfaTaskRecord? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaTaskRecord> list({int count = 10}) {
    return List<ZfaTaskRecord>.generate(count, (index) => single(seed: index));
  }
}

class ZfaTaskRecordWireFixtures {
  ZfaTaskRecordWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaTaskRecordMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('taskId'));
    maps.add(Map<String, Object?>.of(base)..['taskId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('taskName'));
    maps.add(Map<String, Object?>.of(base)..['taskName'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('taskVersion'));
    maps.add(Map<String, Object?>.of(base)..['taskVersion'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('status'));
    maps.add(Map<String, Object?>.of(base)..remove('initialWireInput'));
    maps.add(Map<String, Object?>.of(base)..['initialWireInput'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..remove('ownerId'));
    maps.add(Map<String, Object?>.of(base)..['ownerId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('leaseExpiresAtMillis'));
    maps.add(
      Map<String, Object?>.of(base)..['leaseExpiresAtMillis'] = 'not-an-int',
    );
    maps.add(Map<String, Object?>.of(base)..['parentId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['childKey'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['attemptCount'] = 'not-an-int');
    maps.add(
      Map<String, Object?>.of(base)..['nextAttemptAtMillis'] = 'not-an-int',
    );
    maps.add(Map<String, Object?>.of(base)..['lastFailure'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..['createdAtMillis'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['updatedAtMillis'] = 'not-an-int');
    return maps;
  }
}

final class ZfaTaskCheckpoint
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaTaskCheckpoint({
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.phaseName,
    required this.phaseIndex,
    required this.status,
    required this.wireInput,
    this.wireOutput,
    this.traceId,
  });

  ZfaTaskCheckpoint.fromTrusted({
    required this.taskId,
    required this.taskName,
    required this.taskVersion,
    required this.phaseName,
    required this.phaseIndex,
    required this.status,
    required Map<String, Object?> wireInput,
    Map<String, Object?>? wireOutput,
    this.traceId,
  }) : wireInput = Map<String, Object?>.unmodifiable(wireInput),
       wireOutput = wireOutput == null
           ? null
           : Map<String, Object?>.unmodifiable(wireOutput);

  final String taskId;

  final String taskName;

  final int taskVersion;

  final String phaseName;

  final int phaseIndex;

  final ZfaCheckpointStatus status;

  final Map<String, Object?> wireInput;

  final Map<String, Object?>? wireOutput;

  final String? traceId;

  static const ZfaTaskCheckpointLenses lenses = ZfaTaskCheckpointLenses();

  static const ZorphyValueDescriptor<ZfaTaskCheckpoint> descriptor =
      _ZfaTaskCheckpointDescriptor._();

  static const String taskIdPointer = '/taskId';

  static const String taskNamePointer = '/taskName';

  static const String taskVersionPointer = '/taskVersion';

  static const String phaseNamePointer = '/phaseName';

  static const String phaseIndexPointer = '/phaseIndex';

  static const String statusPointer = '/status';

  static const String wireInputPointer = '/wireInput';

  static const String wireOutputPointer = '/wireOutput';

  static const String traceIdPointer = '/traceId';

  ZfaTaskCheckpointCopyWith get copyWith => _ZfaTaskCheckpointCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaTaskCheckpoint &&
        this.taskId == other.taskId &&
        this.taskName == other.taskName &&
        this.taskVersion == other.taskVersion &&
        this.phaseName == other.phaseName &&
        this.phaseIndex == other.phaseIndex &&
        this.status == other.status &&
        ZorphyCollections.equals(this.wireInput, other.wireInput) &&
        ZorphyCollections.equals(this.wireOutput, other.wireOutput) &&
        this.traceId == other.traceId;
  }

  @override
  int get hashCode => Object.hashAll([
    taskId,
    taskName,
    taskVersion,
    phaseName,
    phaseIndex,
    status,
    ZorphyCollections.hash(wireInput),
    ZorphyCollections.hash(wireOutput),
    traceId,
  ]);

  @override
  String toString() =>
      'ZfaTaskCheckpoint(taskId: ${taskId}, taskName: ${taskName}, taskVersion: ${taskVersion}, phaseName: ${phaseName}, phaseIndex: ${phaseIndex}, status: ${status}, wireInput: ${wireInput}, wireOutput: ${wireOutput}, traceId: ${traceId})';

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
        if (!<String>{
          'taskId',
          'taskName',
          'taskVersion',
          'phaseName',
          'phaseIndex',
          'status',
          'wireInput',
          'wireOutput',
          'traceId',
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
      taskIdPointer,
      violations,
    );
    final Object? raw_taskName = rawMap['taskName'];
    final String? _taskName = _boundaryAs<String>(
      raw_taskName,
      taskNamePointer,
      violations,
    );
    final Object? raw_taskVersion = rawMap['taskVersion'];
    final int? _taskVersion = _boundaryAs<int>(
      raw_taskVersion,
      taskVersionPointer,
      violations,
    );
    final Object? raw_phaseName = rawMap['phaseName'];
    final String? _phaseName = _boundaryAs<String>(
      raw_phaseName,
      phaseNamePointer,
      violations,
    );
    final Object? raw_phaseIndex = rawMap['phaseIndex'];
    final int? _phaseIndex = _boundaryAs<int>(
      raw_phaseIndex,
      phaseIndexPointer,
      violations,
    );
    final Object? raw_status = rawMap['status'];
    final ZfaCheckpointStatus? _status =
        ZorphyPatchWire.enumByName<ZfaCheckpointStatus>(
          ZfaCheckpointStatus.values,
          raw_status,
          statusPointer,
          violations,
        );
    final Object? raw_wireInput = rawMap['wireInput'];
    Map<String, Object?>? _wireInput;
    final map_wireInput = _boundaryObject(
      raw_wireInput,
      wireInputPointer,
      violations,
    );
    if (map_wireInput != null) {
      final decoded_wireInput = <String, Object?>{};
      for (final entry in map_wireInput.entries) {
        final path_wireInput =
            wireInputPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_wireInput[entry.key] == null) {
          decoded_wireInput[entry.key] = null;
        } else {
          final element_wireInput = _boundaryAs<Object?>(
            map_wireInput[entry.key],
            path_wireInput,
            violations,
          );
          if (element_wireInput != null) {
            decoded_wireInput[entry.key] = element_wireInput;
          }
        }
      }
      _wireInput = decoded_wireInput;
    }
    final Object? raw_wireOutput = rawMap['wireOutput'];
    Map<String, Object?>? _wireOutput;
    if (raw_wireOutput != null) {
      final map_wireOutput = _boundaryObject(
        raw_wireOutput,
        wireOutputPointer,
        violations,
      );
      if (map_wireOutput != null) {
        final decoded_wireOutput = <String, Object?>{};
        for (final entry in map_wireOutput.entries) {
          final path_wireOutput =
              wireOutputPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
          if (map_wireOutput[entry.key] == null) {
            decoded_wireOutput[entry.key] = null;
          } else {
            final element_wireOutput = _boundaryAs<Object?>(
              map_wireOutput[entry.key],
              path_wireOutput,
              violations,
            );
            if (element_wireOutput != null) {
              decoded_wireOutput[entry.key] = element_wireOutput;
            }
          }
        }
        _wireOutput = decoded_wireOutput;
      }
    }
    final Object? raw_traceId = rawMap['traceId'];
    String? _traceId;
    if (raw_traceId != null) {
      _traceId = _boundaryAs<String>(raw_traceId, traceIdPointer, violations);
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
        taskName: _taskName!,
        taskVersion: _taskVersion!,
        phaseName: _phaseName!,
        phaseIndex: _phaseIndex!,
        status: _status!,
        wireInput: _wireInput!,
        wireOutput: _wireOutput,
        traceId: _traceId,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaTaskCheckpoint',
      );
    }
    final map = <String, Object?>{};
    map['taskId'] = this.taskId;
    map['taskName'] = this.taskName;
    map['taskVersion'] = this.taskVersion;
    map['phaseName'] = this.phaseName;
    map['phaseIndex'] = this.phaseIndex;
    map['status'] = EnumName(this.status).name;
    map['wireInput'] = this.wireInput;
    final _wireOutput = this.wireOutput;
    if (_wireOutput != null) {
      map['wireOutput'] = _wireOutput;
    }
    final _traceId = this.traceId;
    if (_traceId != null) {
      map['traceId'] = _traceId;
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
      taskIdPointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: taskIdPointer,
        get: (root) => root.taskId,
        set: (root, value) => root.copyWith(taskId: value as String),
      ),
      taskNamePointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: taskNamePointer,
        get: (root) => root.taskName,
        set: (root, value) => root.copyWith(taskName: value as String),
      ),
      taskVersionPointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: taskVersionPointer,
        get: (root) => root.taskVersion,
        set: (root, value) => root.copyWith(taskVersion: value as int),
      ),
      phaseNamePointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: phaseNamePointer,
        get: (root) => root.phaseName,
        set: (root, value) => root.copyWith(phaseName: value as String),
      ),
      phaseIndexPointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: phaseIndexPointer,
        get: (root) => root.phaseIndex,
        set: (root, value) => root.copyWith(phaseIndex: value as int),
      ),
      statusPointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: statusPointer,
        get: (root) => root.status,
        set: (root, value) =>
            root.copyWith(status: value as ZfaCheckpointStatus),
      ),
      wireInputPointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: wireInputPointer,
        get: (root) => root.wireInput,
        set: (root, value) =>
            root.copyWith(wireInput: value as Map<String, Object?>),
      ),
      wireOutputPointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: wireOutputPointer,
        get: (root) => root.wireOutput,
        set: (root, value) =>
            root.copyWith(wireOutput: value as Map<String, Object?>?),
      ),
      traceIdPointer => ZorphyLens<ZfaTaskCheckpoint, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaTaskCheckpointCopyWith {
  ZfaTaskCheckpoint call({
    String? taskId,
    String? taskName,
    int? taskVersion,
    String? phaseName,
    int? phaseIndex,
    ZfaCheckpointStatus? status,
    Map<String, Object?>? wireInput,
    Object? wireOutput = _sentinel,
    Object? traceId = _sentinel,
  });
}

final class _ZfaTaskCheckpointCopyWith implements ZfaTaskCheckpointCopyWith {
  const _ZfaTaskCheckpointCopyWith(this._value);

  final ZfaTaskCheckpoint _value;

  @override
  ZfaTaskCheckpoint call({
    Object? taskId,
    Object? taskName,
    Object? taskVersion,
    Object? phaseName,
    Object? phaseIndex,
    Object? status,
    Object? wireInput,
    Object? wireOutput = _sentinel,
    Object? traceId = _sentinel,
  }) {
    _value;
    return ZfaTaskCheckpoint.fromTrusted(
      taskId: taskId == null ? _value.taskId : taskId as String,
      taskName: taskName == null ? _value.taskName : taskName as String,
      taskVersion: taskVersion == null
          ? _value.taskVersion
          : taskVersion as int,
      phaseName: phaseName == null ? _value.phaseName : phaseName as String,
      phaseIndex: phaseIndex == null ? _value.phaseIndex : phaseIndex as int,
      status: status == null ? _value.status : status as ZfaCheckpointStatus,
      wireInput: wireInput == null
          ? _value.wireInput
          : wireInput as Map<String, Object?>,
      wireOutput: _zorphyCopyWithIdentical(wireOutput, _sentinel)
          ? _value.wireOutput
          : wireOutput as Map<String, Object?>?,
      traceId: _zorphyCopyWithIdentical(traceId, _sentinel)
          ? _value.traceId
          : traceId as String?,
    );
  }
}

class ZfaTaskCheckpointMockData {
  ZfaTaskCheckpointMockData._();

  static ZfaTaskCheckpoint single({int seed = 0, int depth = 0}) {
    return ZfaTaskCheckpoint.fromTrusted(
      taskId: 'taskid-${seed}',
      taskName: 'taskname-${seed}',
      taskVersion: seed % 97 + 227,
      phaseName: 'phasename-${seed}',
      phaseIndex: seed % 97 + 743,
      status:
          ZfaCheckpointStatus.values[seed % ZfaCheckpointStatus.values.length],
      wireInput: {},
      wireOutput: {},
      traceId: 'traceid-${seed}',
    );
  }

  static ZfaTaskCheckpoint? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaTaskCheckpoint> list({int count = 10}) {
    return List<ZfaTaskCheckpoint>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaTaskCheckpointWireFixtures {
  ZfaTaskCheckpointWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaTaskCheckpointMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('taskId'));
    maps.add(Map<String, Object?>.of(base)..['taskId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('taskName'));
    maps.add(Map<String, Object?>.of(base)..['taskName'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('taskVersion'));
    maps.add(Map<String, Object?>.of(base)..['taskVersion'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('phaseName'));
    maps.add(Map<String, Object?>.of(base)..['phaseName'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('phaseIndex'));
    maps.add(Map<String, Object?>.of(base)..['phaseIndex'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('status'));
    maps.add(Map<String, Object?>.of(base)..remove('wireInput'));
    maps.add(Map<String, Object?>.of(base)..['wireInput'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..['wireOutput'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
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

/// Typed lenses over [ZfaTaskRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaTaskRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaTaskRecordLenses {
  const ZfaTaskRecordLenses();

  ZorphyLens<ZfaTaskRecord, String> get taskId =>
      const ZorphyLens<ZfaTaskRecord, String>(
        path: ZfaTaskRecord.taskIdPointer,
        get: _getTaskId,
        set: _setTaskId,
      );

  static String _getTaskId(ZfaTaskRecord root) => root.taskId;

  static ZfaTaskRecord _setTaskId(ZfaTaskRecord root, String value) =>
      root.copyWith(taskId: value);

  ZorphyLens<ZfaTaskRecord, String> get taskName =>
      const ZorphyLens<ZfaTaskRecord, String>(
        path: ZfaTaskRecord.taskNamePointer,
        get: _getTaskName,
        set: _setTaskName,
      );

  static String _getTaskName(ZfaTaskRecord root) => root.taskName;

  static ZfaTaskRecord _setTaskName(ZfaTaskRecord root, String value) =>
      root.copyWith(taskName: value);

  ZorphyLens<ZfaTaskRecord, int> get taskVersion =>
      const ZorphyLens<ZfaTaskRecord, int>(
        path: ZfaTaskRecord.taskVersionPointer,
        get: _getTaskVersion,
        set: _setTaskVersion,
      );

  static int _getTaskVersion(ZfaTaskRecord root) => root.taskVersion;

  static ZfaTaskRecord _setTaskVersion(ZfaTaskRecord root, int value) =>
      root.copyWith(taskVersion: value);

  ZorphyLens<ZfaTaskRecord, ZfaTaskStatus> get status =>
      const ZorphyLens<ZfaTaskRecord, ZfaTaskStatus>(
        path: ZfaTaskRecord.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static ZfaTaskStatus _getStatus(ZfaTaskRecord root) => root.status;

  static ZfaTaskRecord _setStatus(ZfaTaskRecord root, ZfaTaskStatus value) =>
      root.copyWith(status: value);

  ZorphyLens<ZfaTaskRecord, Map<String, Object?>> get initialWireInput =>
      const ZorphyLens<ZfaTaskRecord, Map<String, Object?>>(
        path: ZfaTaskRecord.initialWireInputPointer,
        get: _getInitialWireInput,
        set: _setInitialWireInput,
      );

  static Map<String, Object?> _getInitialWireInput(ZfaTaskRecord root) =>
      root.initialWireInput;

  static ZfaTaskRecord _setInitialWireInput(
    ZfaTaskRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(initialWireInput: value);

  ZorphyLens<ZfaTaskRecord, String> get ownerId =>
      const ZorphyLens<ZfaTaskRecord, String>(
        path: ZfaTaskRecord.ownerIdPointer,
        get: _getOwnerId,
        set: _setOwnerId,
      );

  static String _getOwnerId(ZfaTaskRecord root) => root.ownerId;

  static ZfaTaskRecord _setOwnerId(ZfaTaskRecord root, String value) =>
      root.copyWith(ownerId: value);

  ZorphyLens<ZfaTaskRecord, int> get leaseExpiresAtMillis =>
      const ZorphyLens<ZfaTaskRecord, int>(
        path: ZfaTaskRecord.leaseExpiresAtMillisPointer,
        get: _getLeaseExpiresAtMillis,
        set: _setLeaseExpiresAtMillis,
      );

  static int _getLeaseExpiresAtMillis(ZfaTaskRecord root) =>
      root.leaseExpiresAtMillis;

  static ZfaTaskRecord _setLeaseExpiresAtMillis(
    ZfaTaskRecord root,
    int value,
  ) => root.copyWith(leaseExpiresAtMillis: value);

  ZorphyLens<ZfaTaskRecord, String?> get parentId =>
      const ZorphyLens<ZfaTaskRecord, String?>(
        path: ZfaTaskRecord.parentIdPointer,
        get: _getParentId,
        set: _setParentId,
      );

  static String? _getParentId(ZfaTaskRecord root) => root.parentId;

  static ZfaTaskRecord _setParentId(ZfaTaskRecord root, String? value) =>
      root.copyWith(parentId: value);

  ZorphyLens<ZfaTaskRecord, String?> get childKey =>
      const ZorphyLens<ZfaTaskRecord, String?>(
        path: ZfaTaskRecord.childKeyPointer,
        get: _getChildKey,
        set: _setChildKey,
      );

  static String? _getChildKey(ZfaTaskRecord root) => root.childKey;

  static ZfaTaskRecord _setChildKey(ZfaTaskRecord root, String? value) =>
      root.copyWith(childKey: value);

  ZorphyLens<ZfaTaskRecord, int> get attemptCount =>
      const ZorphyLens<ZfaTaskRecord, int>(
        path: ZfaTaskRecord.attemptCountPointer,
        get: _getAttemptCount,
        set: _setAttemptCount,
      );

  static int _getAttemptCount(ZfaTaskRecord root) => root.attemptCount;

  static ZfaTaskRecord _setAttemptCount(ZfaTaskRecord root, int value) =>
      root.copyWith(attemptCount: value);

  ZorphyLens<ZfaTaskRecord, int?> get nextAttemptAtMillis =>
      const ZorphyLens<ZfaTaskRecord, int?>(
        path: ZfaTaskRecord.nextAttemptAtMillisPointer,
        get: _getNextAttemptAtMillis,
        set: _setNextAttemptAtMillis,
      );

  static int? _getNextAttemptAtMillis(ZfaTaskRecord root) =>
      root.nextAttemptAtMillis;

  static ZfaTaskRecord _setNextAttemptAtMillis(
    ZfaTaskRecord root,
    int? value,
  ) => root.copyWith(nextAttemptAtMillis: value);

  ZorphyLens<ZfaTaskRecord, Map<String, Object?>?> get lastFailure =>
      const ZorphyLens<ZfaTaskRecord, Map<String, Object?>?>(
        path: ZfaTaskRecord.lastFailurePointer,
        get: _getLastFailure,
        set: _setLastFailure,
      );

  static Map<String, Object?>? _getLastFailure(ZfaTaskRecord root) =>
      root.lastFailure;

  static ZfaTaskRecord _setLastFailure(
    ZfaTaskRecord root,
    Map<String, Object?>? value,
  ) => root.copyWith(lastFailure: value);

  ZorphyLens<ZfaTaskRecord, int> get createdAtMillis =>
      const ZorphyLens<ZfaTaskRecord, int>(
        path: ZfaTaskRecord.createdAtMillisPointer,
        get: _getCreatedAtMillis,
        set: _setCreatedAtMillis,
      );

  static int _getCreatedAtMillis(ZfaTaskRecord root) => root.createdAtMillis;

  static ZfaTaskRecord _setCreatedAtMillis(ZfaTaskRecord root, int value) =>
      root.copyWith(createdAtMillis: value);

  ZorphyLens<ZfaTaskRecord, int> get updatedAtMillis =>
      const ZorphyLens<ZfaTaskRecord, int>(
        path: ZfaTaskRecord.updatedAtMillisPointer,
        get: _getUpdatedAtMillis,
        set: _setUpdatedAtMillis,
      );

  static int _getUpdatedAtMillis(ZfaTaskRecord root) => root.updatedAtMillis;

  static ZfaTaskRecord _setUpdatedAtMillis(ZfaTaskRecord root, int value) =>
      root.copyWith(updatedAtMillis: value);
}

/// Typed lenses over [ZfaTaskCheckpoint] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaTaskCheckpoint.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaTaskCheckpointLenses {
  const ZfaTaskCheckpointLenses();

  ZorphyLens<ZfaTaskCheckpoint, String> get taskId =>
      const ZorphyLens<ZfaTaskCheckpoint, String>(
        path: ZfaTaskCheckpoint.taskIdPointer,
        get: _getTaskId,
        set: _setTaskId,
      );

  static String _getTaskId(ZfaTaskCheckpoint root) => root.taskId;

  static ZfaTaskCheckpoint _setTaskId(ZfaTaskCheckpoint root, String value) =>
      root.copyWith(taskId: value);

  ZorphyLens<ZfaTaskCheckpoint, String> get taskName =>
      const ZorphyLens<ZfaTaskCheckpoint, String>(
        path: ZfaTaskCheckpoint.taskNamePointer,
        get: _getTaskName,
        set: _setTaskName,
      );

  static String _getTaskName(ZfaTaskCheckpoint root) => root.taskName;

  static ZfaTaskCheckpoint _setTaskName(ZfaTaskCheckpoint root, String value) =>
      root.copyWith(taskName: value);

  ZorphyLens<ZfaTaskCheckpoint, int> get taskVersion =>
      const ZorphyLens<ZfaTaskCheckpoint, int>(
        path: ZfaTaskCheckpoint.taskVersionPointer,
        get: _getTaskVersion,
        set: _setTaskVersion,
      );

  static int _getTaskVersion(ZfaTaskCheckpoint root) => root.taskVersion;

  static ZfaTaskCheckpoint _setTaskVersion(ZfaTaskCheckpoint root, int value) =>
      root.copyWith(taskVersion: value);

  ZorphyLens<ZfaTaskCheckpoint, String> get phaseName =>
      const ZorphyLens<ZfaTaskCheckpoint, String>(
        path: ZfaTaskCheckpoint.phaseNamePointer,
        get: _getPhaseName,
        set: _setPhaseName,
      );

  static String _getPhaseName(ZfaTaskCheckpoint root) => root.phaseName;

  static ZfaTaskCheckpoint _setPhaseName(
    ZfaTaskCheckpoint root,
    String value,
  ) => root.copyWith(phaseName: value);

  ZorphyLens<ZfaTaskCheckpoint, int> get phaseIndex =>
      const ZorphyLens<ZfaTaskCheckpoint, int>(
        path: ZfaTaskCheckpoint.phaseIndexPointer,
        get: _getPhaseIndex,
        set: _setPhaseIndex,
      );

  static int _getPhaseIndex(ZfaTaskCheckpoint root) => root.phaseIndex;

  static ZfaTaskCheckpoint _setPhaseIndex(ZfaTaskCheckpoint root, int value) =>
      root.copyWith(phaseIndex: value);

  ZorphyLens<ZfaTaskCheckpoint, ZfaCheckpointStatus> get status =>
      const ZorphyLens<ZfaTaskCheckpoint, ZfaCheckpointStatus>(
        path: ZfaTaskCheckpoint.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static ZfaCheckpointStatus _getStatus(ZfaTaskCheckpoint root) => root.status;

  static ZfaTaskCheckpoint _setStatus(
    ZfaTaskCheckpoint root,
    ZfaCheckpointStatus value,
  ) => root.copyWith(status: value);

  ZorphyLens<ZfaTaskCheckpoint, Map<String, Object?>> get wireInput =>
      const ZorphyLens<ZfaTaskCheckpoint, Map<String, Object?>>(
        path: ZfaTaskCheckpoint.wireInputPointer,
        get: _getWireInput,
        set: _setWireInput,
      );

  static Map<String, Object?> _getWireInput(ZfaTaskCheckpoint root) =>
      root.wireInput;

  static ZfaTaskCheckpoint _setWireInput(
    ZfaTaskCheckpoint root,
    Map<String, Object?> value,
  ) => root.copyWith(wireInput: value);

  ZorphyLens<ZfaTaskCheckpoint, Map<String, Object?>?> get wireOutput =>
      const ZorphyLens<ZfaTaskCheckpoint, Map<String, Object?>?>(
        path: ZfaTaskCheckpoint.wireOutputPointer,
        get: _getWireOutput,
        set: _setWireOutput,
      );

  static Map<String, Object?>? _getWireOutput(ZfaTaskCheckpoint root) =>
      root.wireOutput;

  static ZfaTaskCheckpoint _setWireOutput(
    ZfaTaskCheckpoint root,
    Map<String, Object?>? value,
  ) => root.copyWith(wireOutput: value);

  ZorphyLens<ZfaTaskCheckpoint, String?> get traceId =>
      const ZorphyLens<ZfaTaskCheckpoint, String?>(
        path: ZfaTaskCheckpoint.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String? _getTraceId(ZfaTaskCheckpoint root) => root.traceId;

  static ZfaTaskCheckpoint _setTraceId(ZfaTaskCheckpoint root, String? value) =>
      root.copyWith(traceId: value);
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
        pointer: ZfaTaskRecord.taskIdPointer,
        get: _getTaskId,
        set: _setTaskId,
      );

  static const ZorphyField<ZfaTaskRecord, String> taskName =
      ZorphyField<ZfaTaskRecord, String>(
        name: 'taskName',
        jsonKey: 'taskName',
        pointer: ZfaTaskRecord.taskNamePointer,
        get: _getTaskName,
        set: _setTaskName,
      );

  static const ZorphyField<ZfaTaskRecord, int> taskVersion =
      ZorphyField<ZfaTaskRecord, int>(
        name: 'taskVersion',
        jsonKey: 'taskVersion',
        pointer: ZfaTaskRecord.taskVersionPointer,
        get: _getTaskVersion,
        set: _setTaskVersion,
      );

  static const ZorphyField<ZfaTaskRecord, ZfaTaskStatus> status =
      ZorphyField<ZfaTaskRecord, ZfaTaskStatus>(
        name: 'status',
        jsonKey: 'status',
        pointer: ZfaTaskRecord.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static const ZorphyField<ZfaTaskRecord, Map<String, Object?>>
  initialWireInput = ZorphyField<ZfaTaskRecord, Map<String, Object?>>(
    name: 'initialWireInput',
    jsonKey: 'initialWireInput',
    pointer: ZfaTaskRecord.initialWireInputPointer,
    get: _getInitialWireInput,
    set: _setInitialWireInput,
  );

  static const ZorphyField<ZfaTaskRecord, String> ownerId =
      ZorphyField<ZfaTaskRecord, String>(
        name: 'ownerId',
        jsonKey: 'ownerId',
        pointer: ZfaTaskRecord.ownerIdPointer,
        get: _getOwnerId,
        set: _setOwnerId,
      );

  static const ZorphyField<ZfaTaskRecord, int> leaseExpiresAtMillis =
      ZorphyField<ZfaTaskRecord, int>(
        name: 'leaseExpiresAtMillis',
        jsonKey: 'leaseExpiresAtMillis',
        pointer: ZfaTaskRecord.leaseExpiresAtMillisPointer,
        get: _getLeaseExpiresAtMillis,
        set: _setLeaseExpiresAtMillis,
      );

  static const ZorphyField<ZfaTaskRecord, String?> parentId =
      ZorphyField<ZfaTaskRecord, String?>(
        name: 'parentId',
        jsonKey: 'parentId',
        pointer: ZfaTaskRecord.parentIdPointer,
        get: _getParentId,
        set: _setParentId,
      );

  static const ZorphyField<ZfaTaskRecord, String?> childKey =
      ZorphyField<ZfaTaskRecord, String?>(
        name: 'childKey',
        jsonKey: 'childKey',
        pointer: ZfaTaskRecord.childKeyPointer,
        get: _getChildKey,
        set: _setChildKey,
      );

  static const ZorphyField<ZfaTaskRecord, int> attemptCount =
      ZorphyField<ZfaTaskRecord, int>(
        name: 'attemptCount',
        jsonKey: 'attemptCount',
        pointer: ZfaTaskRecord.attemptCountPointer,
        get: _getAttemptCount,
        set: _setAttemptCount,
      );

  static const ZorphyField<ZfaTaskRecord, int?> nextAttemptAtMillis =
      ZorphyField<ZfaTaskRecord, int?>(
        name: 'nextAttemptAtMillis',
        jsonKey: 'nextAttemptAtMillis',
        pointer: ZfaTaskRecord.nextAttemptAtMillisPointer,
        get: _getNextAttemptAtMillis,
        set: _setNextAttemptAtMillis,
      );

  static const ZorphyField<ZfaTaskRecord, Map<String, Object?>?> lastFailure =
      ZorphyField<ZfaTaskRecord, Map<String, Object?>?>(
        name: 'lastFailure',
        jsonKey: 'lastFailure',
        pointer: ZfaTaskRecord.lastFailurePointer,
        get: _getLastFailure,
        set: _setLastFailure,
      );

  static const ZorphyField<ZfaTaskRecord, int> createdAtMillis =
      ZorphyField<ZfaTaskRecord, int>(
        name: 'createdAtMillis',
        jsonKey: 'createdAtMillis',
        pointer: ZfaTaskRecord.createdAtMillisPointer,
        get: _getCreatedAtMillis,
        set: _setCreatedAtMillis,
      );

  static const ZorphyField<ZfaTaskRecord, int> updatedAtMillis =
      ZorphyField<ZfaTaskRecord, int>(
        name: 'updatedAtMillis',
        jsonKey: 'updatedAtMillis',
        pointer: ZfaTaskRecord.updatedAtMillisPointer,
        get: _getUpdatedAtMillis,
        set: _setUpdatedAtMillis,
      );

  static final List<ZorphyField<ZfaTaskRecord, Object?>> all =
      List.unmodifiable([
        taskId.asObject,
        taskName.asObject,
        taskVersion.asObject,
        status.asObject,
        initialWireInput.asObject,
        ownerId.asObject,
        leaseExpiresAtMillis.asObject,
        parentId.asObject,
        childKey.asObject,
        attemptCount.asObject,
        nextAttemptAtMillis.asObject,
        lastFailure.asObject,
        createdAtMillis.asObject,
        updatedAtMillis.asObject,
      ]);

  static String _getTaskId(ZfaTaskRecord root) => root.taskId;

  static ZfaTaskRecord _setTaskId(ZfaTaskRecord root, String value) =>
      root.copyWith(taskId: value);

  static String _getTaskName(ZfaTaskRecord root) => root.taskName;

  static ZfaTaskRecord _setTaskName(ZfaTaskRecord root, String value) =>
      root.copyWith(taskName: value);

  static int _getTaskVersion(ZfaTaskRecord root) => root.taskVersion;

  static ZfaTaskRecord _setTaskVersion(ZfaTaskRecord root, int value) =>
      root.copyWith(taskVersion: value);

  static ZfaTaskStatus _getStatus(ZfaTaskRecord root) => root.status;

  static ZfaTaskRecord _setStatus(ZfaTaskRecord root, ZfaTaskStatus value) =>
      root.copyWith(status: value);

  static Map<String, Object?> _getInitialWireInput(ZfaTaskRecord root) =>
      root.initialWireInput;

  static ZfaTaskRecord _setInitialWireInput(
    ZfaTaskRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(initialWireInput: value);

  static String _getOwnerId(ZfaTaskRecord root) => root.ownerId;

  static ZfaTaskRecord _setOwnerId(ZfaTaskRecord root, String value) =>
      root.copyWith(ownerId: value);

  static int _getLeaseExpiresAtMillis(ZfaTaskRecord root) =>
      root.leaseExpiresAtMillis;

  static ZfaTaskRecord _setLeaseExpiresAtMillis(
    ZfaTaskRecord root,
    int value,
  ) => root.copyWith(leaseExpiresAtMillis: value);

  static String? _getParentId(ZfaTaskRecord root) => root.parentId;

  static ZfaTaskRecord _setParentId(ZfaTaskRecord root, String? value) =>
      root.copyWith(parentId: value);

  static String? _getChildKey(ZfaTaskRecord root) => root.childKey;

  static ZfaTaskRecord _setChildKey(ZfaTaskRecord root, String? value) =>
      root.copyWith(childKey: value);

  static int _getAttemptCount(ZfaTaskRecord root) => root.attemptCount;

  static ZfaTaskRecord _setAttemptCount(ZfaTaskRecord root, int value) =>
      root.copyWith(attemptCount: value);

  static int? _getNextAttemptAtMillis(ZfaTaskRecord root) =>
      root.nextAttemptAtMillis;

  static ZfaTaskRecord _setNextAttemptAtMillis(
    ZfaTaskRecord root,
    int? value,
  ) => root.copyWith(nextAttemptAtMillis: value);

  static Map<String, Object?>? _getLastFailure(ZfaTaskRecord root) =>
      root.lastFailure;

  static ZfaTaskRecord _setLastFailure(
    ZfaTaskRecord root,
    Map<String, Object?>? value,
  ) => root.copyWith(lastFailure: value);

  static int _getCreatedAtMillis(ZfaTaskRecord root) => root.createdAtMillis;

  static ZfaTaskRecord _setCreatedAtMillis(ZfaTaskRecord root, int value) =>
      root.copyWith(createdAtMillis: value);

  static int _getUpdatedAtMillis(ZfaTaskRecord root) => root.updatedAtMillis;

  static ZfaTaskRecord _setUpdatedAtMillis(ZfaTaskRecord root, int value) =>
      root.copyWith(updatedAtMillis: value);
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
        pointer: ZfaTaskCheckpoint.taskIdPointer,
        get: _getTaskId,
        set: _setTaskId,
      );

  static const ZorphyField<ZfaTaskCheckpoint, String> taskName =
      ZorphyField<ZfaTaskCheckpoint, String>(
        name: 'taskName',
        jsonKey: 'taskName',
        pointer: ZfaTaskCheckpoint.taskNamePointer,
        get: _getTaskName,
        set: _setTaskName,
      );

  static const ZorphyField<ZfaTaskCheckpoint, int> taskVersion =
      ZorphyField<ZfaTaskCheckpoint, int>(
        name: 'taskVersion',
        jsonKey: 'taskVersion',
        pointer: ZfaTaskCheckpoint.taskVersionPointer,
        get: _getTaskVersion,
        set: _setTaskVersion,
      );

  static const ZorphyField<ZfaTaskCheckpoint, String> phaseName =
      ZorphyField<ZfaTaskCheckpoint, String>(
        name: 'phaseName',
        jsonKey: 'phaseName',
        pointer: ZfaTaskCheckpoint.phaseNamePointer,
        get: _getPhaseName,
        set: _setPhaseName,
      );

  static const ZorphyField<ZfaTaskCheckpoint, int> phaseIndex =
      ZorphyField<ZfaTaskCheckpoint, int>(
        name: 'phaseIndex',
        jsonKey: 'phaseIndex',
        pointer: ZfaTaskCheckpoint.phaseIndexPointer,
        get: _getPhaseIndex,
        set: _setPhaseIndex,
      );

  static const ZorphyField<ZfaTaskCheckpoint, ZfaCheckpointStatus> status =
      ZorphyField<ZfaTaskCheckpoint, ZfaCheckpointStatus>(
        name: 'status',
        jsonKey: 'status',
        pointer: ZfaTaskCheckpoint.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static const ZorphyField<ZfaTaskCheckpoint, Map<String, Object?>> wireInput =
      ZorphyField<ZfaTaskCheckpoint, Map<String, Object?>>(
        name: 'wireInput',
        jsonKey: 'wireInput',
        pointer: ZfaTaskCheckpoint.wireInputPointer,
        get: _getWireInput,
        set: _setWireInput,
      );

  static const ZorphyField<ZfaTaskCheckpoint, Map<String, Object?>?>
  wireOutput = ZorphyField<ZfaTaskCheckpoint, Map<String, Object?>?>(
    name: 'wireOutput',
    jsonKey: 'wireOutput',
    pointer: ZfaTaskCheckpoint.wireOutputPointer,
    get: _getWireOutput,
    set: _setWireOutput,
  );

  static const ZorphyField<ZfaTaskCheckpoint, String?> traceId =
      ZorphyField<ZfaTaskCheckpoint, String?>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: ZfaTaskCheckpoint.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static final List<ZorphyField<ZfaTaskCheckpoint, Object?>> all =
      List.unmodifiable([
        taskId.asObject,
        taskName.asObject,
        taskVersion.asObject,
        phaseName.asObject,
        phaseIndex.asObject,
        status.asObject,
        wireInput.asObject,
        wireOutput.asObject,
        traceId.asObject,
      ]);

  static String _getTaskId(ZfaTaskCheckpoint root) => root.taskId;

  static ZfaTaskCheckpoint _setTaskId(ZfaTaskCheckpoint root, String value) =>
      root.copyWith(taskId: value);

  static String _getTaskName(ZfaTaskCheckpoint root) => root.taskName;

  static ZfaTaskCheckpoint _setTaskName(ZfaTaskCheckpoint root, String value) =>
      root.copyWith(taskName: value);

  static int _getTaskVersion(ZfaTaskCheckpoint root) => root.taskVersion;

  static ZfaTaskCheckpoint _setTaskVersion(ZfaTaskCheckpoint root, int value) =>
      root.copyWith(taskVersion: value);

  static String _getPhaseName(ZfaTaskCheckpoint root) => root.phaseName;

  static ZfaTaskCheckpoint _setPhaseName(
    ZfaTaskCheckpoint root,
    String value,
  ) => root.copyWith(phaseName: value);

  static int _getPhaseIndex(ZfaTaskCheckpoint root) => root.phaseIndex;

  static ZfaTaskCheckpoint _setPhaseIndex(ZfaTaskCheckpoint root, int value) =>
      root.copyWith(phaseIndex: value);

  static ZfaCheckpointStatus _getStatus(ZfaTaskCheckpoint root) => root.status;

  static ZfaTaskCheckpoint _setStatus(
    ZfaTaskCheckpoint root,
    ZfaCheckpointStatus value,
  ) => root.copyWith(status: value);

  static Map<String, Object?> _getWireInput(ZfaTaskCheckpoint root) =>
      root.wireInput;

  static ZfaTaskCheckpoint _setWireInput(
    ZfaTaskCheckpoint root,
    Map<String, Object?> value,
  ) => root.copyWith(wireInput: value);

  static Map<String, Object?>? _getWireOutput(ZfaTaskCheckpoint root) =>
      root.wireOutput;

  static ZfaTaskCheckpoint _setWireOutput(
    ZfaTaskCheckpoint root,
    Map<String, Object?>? value,
  ) => root.copyWith(wireOutput: value);

  static String? _getTraceId(ZfaTaskCheckpoint root) => root.traceId;

  static ZfaTaskCheckpoint _setTraceId(ZfaTaskCheckpoint root, String? value) =>
      root.copyWith(traceId: value);
}

/// The reflection-free value descriptor for [ZfaTaskRecord] (arrrrny/zorphy#1167).
final class _ZfaTaskRecordDescriptor
    implements ZorphyValueDescriptor<ZfaTaskRecord> {
  const _ZfaTaskRecordDescriptor._();

  static final List<ZorphyDescriptorField<ZfaTaskRecord, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'taskId',
      (entity) => entity.taskId,
      (entity, value) => entity.copyWith(taskId: value as String),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'taskName',
      (entity) => entity.taskName,
      (entity, value) => entity.copyWith(taskName: value as String),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'taskVersion',
      (entity) => entity.taskVersion,
      (entity, value) => entity.copyWith(taskVersion: value as int),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'status',
      (entity) => entity.status,
      (entity, value) => entity.copyWith(status: value as ZfaTaskStatus),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'initialWireInput',
      (entity) => entity.initialWireInput,
      (entity, value) =>
          entity.copyWith(initialWireInput: value as Map<String, Object?>),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'ownerId',
      (entity) => entity.ownerId,
      (entity, value) => entity.copyWith(ownerId: value as String),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'leaseExpiresAtMillis',
      (entity) => entity.leaseExpiresAtMillis,
      (entity, value) => entity.copyWith(leaseExpiresAtMillis: value as int),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'parentId',
      (entity) => entity.parentId,
      (entity, value) => entity.copyWith(parentId: value as String?),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'childKey',
      (entity) => entity.childKey,
      (entity, value) => entity.copyWith(childKey: value as String?),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'attemptCount',
      (entity) => entity.attemptCount,
      (entity, value) => entity.copyWith(attemptCount: value as int),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'nextAttemptAtMillis',
      (entity) => entity.nextAttemptAtMillis,
      (entity, value) => entity.copyWith(nextAttemptAtMillis: value as int?),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'lastFailure',
      (entity) => entity.lastFailure,
      (entity, value) =>
          entity.copyWith(lastFailure: value as Map<String, Object?>?),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'createdAtMillis',
      (entity) => entity.createdAtMillis,
      (entity, value) => entity.copyWith(createdAtMillis: value as int),
    )),
    (ZorphyDescriptorField<ZfaTaskRecord, Object?>(
      'updatedAtMillis',
      (entity) => entity.updatedAtMillis,
      (entity, value) => entity.copyWith(updatedAtMillis: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaTaskRecord.taskIdPointer,
    ZfaTaskRecord.taskNamePointer,
    ZfaTaskRecord.taskVersionPointer,
    ZfaTaskRecord.statusPointer,
    ZfaTaskRecord.initialWireInputPointer,
    ZfaTaskRecord.ownerIdPointer,
    ZfaTaskRecord.leaseExpiresAtMillisPointer,
    ZfaTaskRecord.parentIdPointer,
    ZfaTaskRecord.childKeyPointer,
    ZfaTaskRecord.attemptCountPointer,
    ZfaTaskRecord.nextAttemptAtMillisPointer,
    ZfaTaskRecord.lastFailurePointer,
    ZfaTaskRecord.createdAtMillisPointer,
    ZfaTaskRecord.updatedAtMillisPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaTaskRecord.taskIdPointer,
    ZfaTaskRecord.taskNamePointer,
    ZfaTaskRecord.taskVersionPointer,
    ZfaTaskRecord.statusPointer,
    ZfaTaskRecord.initialWireInputPointer,
    ZfaTaskRecord.ownerIdPointer,
    ZfaTaskRecord.leaseExpiresAtMillisPointer,
    ZfaTaskRecord.parentIdPointer,
    ZfaTaskRecord.childKeyPointer,
    ZfaTaskRecord.attemptCountPointer,
    ZfaTaskRecord.nextAttemptAtMillisPointer,
    ZfaTaskRecord.lastFailurePointer,
    ZfaTaskRecord.createdAtMillisPointer,
    ZfaTaskRecord.updatedAtMillisPointer,
  ];

  String get typeName {
    return 'ZfaTaskRecord';
  }

  List<ZorphyDescriptorField<ZfaTaskRecord, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'taskId',
        (entity) => entity.taskId,
        (entity, value) => entity.copyWith(taskId: value as String),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'taskName',
        (entity) => entity.taskName,
        (entity, value) => entity.copyWith(taskName: value as String),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'taskVersion',
        (entity) => entity.taskVersion,
        (entity, value) => entity.copyWith(taskVersion: value as int),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'status',
        (entity) => entity.status,
        (entity, value) => entity.copyWith(status: value as ZfaTaskStatus),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'initialWireInput',
        (entity) => entity.initialWireInput,
        (entity, value) =>
            entity.copyWith(initialWireInput: value as Map<String, Object?>),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'ownerId',
        (entity) => entity.ownerId,
        (entity, value) => entity.copyWith(ownerId: value as String),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'leaseExpiresAtMillis',
        (entity) => entity.leaseExpiresAtMillis,
        (entity, value) => entity.copyWith(leaseExpiresAtMillis: value as int),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'parentId',
        (entity) => entity.parentId,
        (entity, value) => entity.copyWith(parentId: value as String?),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'childKey',
        (entity) => entity.childKey,
        (entity, value) => entity.copyWith(childKey: value as String?),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'attemptCount',
        (entity) => entity.attemptCount,
        (entity, value) => entity.copyWith(attemptCount: value as int),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'nextAttemptAtMillis',
        (entity) => entity.nextAttemptAtMillis,
        (entity, value) => entity.copyWith(nextAttemptAtMillis: value as int?),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'lastFailure',
        (entity) => entity.lastFailure,
        (entity, value) =>
            entity.copyWith(lastFailure: value as Map<String, Object?>?),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'createdAtMillis',
        (entity) => entity.createdAtMillis,
        (entity, value) => entity.copyWith(createdAtMillis: value as int),
      ),
      ZorphyDescriptorField<ZfaTaskRecord, Object?>(
        'updatedAtMillis',
        (entity) => entity.updatedAtMillis,
        (entity, value) => entity.copyWith(updatedAtMillis: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaTaskRecord entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaTaskRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaTaskRecord.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaTaskRecord, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaTaskRecord, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [ZfaTaskCheckpoint] (arrrrny/zorphy#1167).
final class _ZfaTaskCheckpointDescriptor
    implements ZorphyValueDescriptor<ZfaTaskCheckpoint> {
  const _ZfaTaskCheckpointDescriptor._();

  static final List<ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'taskId',
      (entity) => entity.taskId,
      (entity, value) => entity.copyWith(taskId: value as String),
    )),
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'taskName',
      (entity) => entity.taskName,
      (entity, value) => entity.copyWith(taskName: value as String),
    )),
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'taskVersion',
      (entity) => entity.taskVersion,
      (entity, value) => entity.copyWith(taskVersion: value as int),
    )),
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'phaseName',
      (entity) => entity.phaseName,
      (entity, value) => entity.copyWith(phaseName: value as String),
    )),
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'phaseIndex',
      (entity) => entity.phaseIndex,
      (entity, value) => entity.copyWith(phaseIndex: value as int),
    )),
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'status',
      (entity) => entity.status,
      (entity, value) => entity.copyWith(status: value as ZfaCheckpointStatus),
    )),
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'wireInput',
      (entity) => entity.wireInput,
      (entity, value) =>
          entity.copyWith(wireInput: value as Map<String, Object?>),
    )),
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'wireOutput',
      (entity) => entity.wireOutput,
      (entity, value) =>
          entity.copyWith(wireOutput: value as Map<String, Object?>?),
    )),
    (ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaTaskCheckpoint.taskIdPointer,
    ZfaTaskCheckpoint.taskNamePointer,
    ZfaTaskCheckpoint.taskVersionPointer,
    ZfaTaskCheckpoint.phaseNamePointer,
    ZfaTaskCheckpoint.phaseIndexPointer,
    ZfaTaskCheckpoint.statusPointer,
    ZfaTaskCheckpoint.wireInputPointer,
    ZfaTaskCheckpoint.wireOutputPointer,
    ZfaTaskCheckpoint.traceIdPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaTaskCheckpoint.taskIdPointer,
    ZfaTaskCheckpoint.taskNamePointer,
    ZfaTaskCheckpoint.taskVersionPointer,
    ZfaTaskCheckpoint.phaseNamePointer,
    ZfaTaskCheckpoint.phaseIndexPointer,
    ZfaTaskCheckpoint.statusPointer,
    ZfaTaskCheckpoint.wireInputPointer,
    ZfaTaskCheckpoint.wireOutputPointer,
    ZfaTaskCheckpoint.traceIdPointer,
  ];

  String get typeName {
    return 'ZfaTaskCheckpoint';
  }

  List<ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'taskId',
        (entity) => entity.taskId,
        (entity, value) => entity.copyWith(taskId: value as String),
      ),
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'taskName',
        (entity) => entity.taskName,
        (entity, value) => entity.copyWith(taskName: value as String),
      ),
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'taskVersion',
        (entity) => entity.taskVersion,
        (entity, value) => entity.copyWith(taskVersion: value as int),
      ),
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'phaseName',
        (entity) => entity.phaseName,
        (entity, value) => entity.copyWith(phaseName: value as String),
      ),
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'phaseIndex',
        (entity) => entity.phaseIndex,
        (entity, value) => entity.copyWith(phaseIndex: value as int),
      ),
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'status',
        (entity) => entity.status,
        (entity, value) =>
            entity.copyWith(status: value as ZfaCheckpointStatus),
      ),
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'wireInput',
        (entity) => entity.wireInput,
        (entity, value) =>
            entity.copyWith(wireInput: value as Map<String, Object?>),
      ),
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'wireOutput',
        (entity) => entity.wireOutput,
        (entity, value) =>
            entity.copyWith(wireOutput: value as Map<String, Object?>?),
      ),
      ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaTaskCheckpoint entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaTaskCheckpoint> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaTaskCheckpoint.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaTaskCheckpoint, Object?>?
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
