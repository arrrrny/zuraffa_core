// dart format width=80
part of 'zfa_layer_spec.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

sealed class ZfaPersistenceDescriptor
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const ZfaPersistenceDescriptor();

  const factory ZfaPersistenceDescriptor.inMemory() =
      InMemoryPersistenceDescriptor.fromTrusted;

  const factory ZfaPersistenceDescriptor.hiveCe({required String boxName}) =
      HiveCePersistenceDescriptor.fromTrusted;

  factory ZfaPersistenceDescriptor.sqlite({
    String tasksTable = 'zfa_tasks',
    String checkpointsTable = 'zfa_task_checkpoints',
    String idempotencyTable = 'zfa_idempotency',
    String journalTable = 'zfa_wal_journal',
    String outboxTable = 'zfa_sync_outbox',
  }) => SqlitePersistenceDescriptor.fromTrusted(
    tasksTable: tasksTable,
    checkpointsTable: checkpointsTable,
    idempotencyTable: idempotencyTable,
    journalTable: journalTable,
    outboxTable: outboxTable,
  );

  factory ZfaPersistenceDescriptor.fileWal({
    required String directoryPath,
    int schemaVersion = 1,
  }) => FileWalPersistenceDescriptor.fromTrusted(
    directoryPath: directoryPath,
    schemaVersion: schemaVersion,
  );

  static const String boxNamePointer = '/boxName';

  static const String tasksTablePointer = '/tasksTable';

  static const String checkpointsTablePointer = '/checkpointsTable';

  static const String idempotencyTablePointer = '/idempotencyTable';

  static const String journalTablePointer = '/journalTable';

  static const String outboxTablePointer = '/outboxTable';

  static const String directoryPathPointer = '/directoryPath';

  static const String schemaVersionPointer = '/schemaVersion';

  static ZorphyBoundaryResult<ZfaPersistenceDescriptor> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'in_memory_persistence_descriptor':
          return InMemoryPersistenceDescriptor.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ZfaPersistenceDescriptor>>(
            (value) => BoundaryOk<ZfaPersistenceDescriptor>(value),
            (error) => BoundaryErr<ZfaPersistenceDescriptor>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'hive_ce_persistence_descriptor':
          return HiveCePersistenceDescriptor.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ZfaPersistenceDescriptor>>(
            (value) => BoundaryOk<ZfaPersistenceDescriptor>(value),
            (error) => BoundaryErr<ZfaPersistenceDescriptor>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'sqlite_persistence_descriptor':
          return SqlitePersistenceDescriptor.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ZfaPersistenceDescriptor>>(
            (value) => BoundaryOk<ZfaPersistenceDescriptor>(value),
            (error) => BoundaryErr<ZfaPersistenceDescriptor>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'file_wal_persistence_descriptor':
          return FileWalPersistenceDescriptor.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ZfaPersistenceDescriptor>>(
            (value) => BoundaryOk<ZfaPersistenceDescriptor>(value),
            (error) => BoundaryErr<ZfaPersistenceDescriptor>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<ZfaPersistenceDescriptor>(
      targetType: 'ZfaPersistenceDescriptor',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: in_memory_persistence_descriptor, hive_ce_persistence_descriptor, sqlite_persistence_descriptor, file_wal_persistence_descriptor)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
  static ZorphyBoundaryResult<ZfaPersistenceDescriptor> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaPersistenceDescriptor.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaPersistenceDescriptor].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaPersistenceDescriptor, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      boxNamePointer => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: boxNamePointer,
        get: (root) => switch (root) {
          HiveCePersistenceDescriptor _node => _node.boxName,
          _ => null,
        },
        set: (root, value) => switch (root) {
          HiveCePersistenceDescriptor _node => _node.copyWith(
            boxName: value as String,
          ),
          _ => root,
        },
      ),
      tasksTablePointer => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: tasksTablePointer,
        get: (root) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.tasksTable,
          _ => null,
        },
        set: (root, value) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.copyWith(
            tasksTable: value as String,
          ),
          _ => root,
        },
      ),
      checkpointsTablePointer => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: checkpointsTablePointer,
        get: (root) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.checkpointsTable,
          _ => null,
        },
        set: (root, value) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.copyWith(
            checkpointsTable: value as String,
          ),
          _ => root,
        },
      ),
      idempotencyTablePointer => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: idempotencyTablePointer,
        get: (root) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.idempotencyTable,
          _ => null,
        },
        set: (root, value) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.copyWith(
            idempotencyTable: value as String,
          ),
          _ => root,
        },
      ),
      journalTablePointer => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: journalTablePointer,
        get: (root) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.journalTable,
          _ => null,
        },
        set: (root, value) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.copyWith(
            journalTable: value as String,
          ),
          _ => root,
        },
      ),
      outboxTablePointer => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: outboxTablePointer,
        get: (root) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.outboxTable,
          _ => null,
        },
        set: (root, value) => switch (root) {
          SqlitePersistenceDescriptor _node => _node.copyWith(
            outboxTable: value as String,
          ),
          _ => root,
        },
      ),
      directoryPathPointer => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: directoryPathPointer,
        get: (root) => switch (root) {
          FileWalPersistenceDescriptor _node => _node.directoryPath,
          _ => null,
        },
        set: (root, value) => switch (root) {
          FileWalPersistenceDescriptor _node => _node.copyWith(
            directoryPath: value as String,
          ),
          _ => root,
        },
      ),
      schemaVersionPointer => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: schemaVersionPointer,
        get: (root) => switch (root) {
          FileWalPersistenceDescriptor _node => _node.schemaVersion,
          _ => null,
        },
        set: (root, value) => switch (root) {
          FileWalPersistenceDescriptor _node => _node.copyWith(
            schemaVersion: value as int,
          ),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class InMemoryPersistenceDescriptor extends ZfaPersistenceDescriptor
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const InMemoryPersistenceDescriptor.fromTrusted();

  const InMemoryPersistenceDescriptor();

  InMemoryPersistenceDescriptorCopyWith get copyWith =>
      _InMemoryPersistenceDescriptorCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is InMemoryPersistenceDescriptor;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'InMemoryPersistenceDescriptor';

  static ZorphyBoundaryResult<InMemoryPersistenceDescriptor> fromWire(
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
      return BoundaryErr<InMemoryPersistenceDescriptor>(
        targetType: 'InMemoryPersistenceDescriptor',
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
      return BoundaryErr<InMemoryPersistenceDescriptor>(
        targetType: 'InMemoryPersistenceDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<InMemoryPersistenceDescriptor>(
      InMemoryPersistenceDescriptor.fromTrusted(),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding InMemoryPersistenceDescriptor',
      );
    }
    final map = <String, Object?>{'kind': 'in_memory_persistence_descriptor'};
    return map;
  }

  static ZorphyBoundaryResult<InMemoryPersistenceDescriptor> fromJson(
    Map<String, dynamic> json,
  ) {
    return InMemoryPersistenceDescriptor.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [InMemoryPersistenceDescriptor].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<InMemoryPersistenceDescriptor, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class InMemoryPersistenceDescriptorCopyWith {
  InMemoryPersistenceDescriptor call();
}

final class _InMemoryPersistenceDescriptorCopyWith
    implements InMemoryPersistenceDescriptorCopyWith {
  const _InMemoryPersistenceDescriptorCopyWith(this._value);

  final InMemoryPersistenceDescriptor _value;

  @override
  InMemoryPersistenceDescriptor call() {
    _value;
    return InMemoryPersistenceDescriptor.fromTrusted();
  }
}

final class HiveCePersistenceDescriptor extends ZfaPersistenceDescriptor
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const HiveCePersistenceDescriptor({required this.boxName});

  const HiveCePersistenceDescriptor.fromTrusted({required this.boxName});

  final String boxName;

  static const HiveCePersistenceDescriptorLenses lenses =
      HiveCePersistenceDescriptorLenses();

  static const String boxNamePointer = '/boxName';

  HiveCePersistenceDescriptorCopyWith get copyWith =>
      _HiveCePersistenceDescriptorCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HiveCePersistenceDescriptor &&
        this.boxName == other.boxName;
  }

  @override
  int get hashCode => Object.hashAll([boxName]);

  @override
  String toString() => 'HiveCePersistenceDescriptor(boxName: ${boxName})';

  static ZorphyBoundaryResult<HiveCePersistenceDescriptor> fromWire(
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
      return BoundaryErr<HiveCePersistenceDescriptor>(
        targetType: 'HiveCePersistenceDescriptor',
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
        if (!<String>{'boxName', 'kind'}.contains(key)) {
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
    final Object? raw_boxName = rawMap['boxName'];
    final String? _boxName = _boundaryAs<String>(
      raw_boxName,
      boxNamePointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<HiveCePersistenceDescriptor>(
        targetType: 'HiveCePersistenceDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<HiveCePersistenceDescriptor>(
      HiveCePersistenceDescriptor.fromTrusted(boxName: _boxName!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding HiveCePersistenceDescriptor',
      );
    }
    final map = <String, Object?>{'kind': 'hive_ce_persistence_descriptor'};
    map['boxName'] = this.boxName;
    return map;
  }

  static ZorphyBoundaryResult<HiveCePersistenceDescriptor> fromJson(
    Map<String, dynamic> json,
  ) {
    return HiveCePersistenceDescriptor.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [HiveCePersistenceDescriptor].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<HiveCePersistenceDescriptor, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      boxNamePointer => ZorphyLens<HiveCePersistenceDescriptor, Object?>(
        path: boxNamePointer,
        get: (root) => root.boxName,
        set: (root, value) => root.copyWith(boxName: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class HiveCePersistenceDescriptorCopyWith {
  HiveCePersistenceDescriptor call({String? boxName});
}

final class _HiveCePersistenceDescriptorCopyWith
    implements HiveCePersistenceDescriptorCopyWith {
  const _HiveCePersistenceDescriptorCopyWith(this._value);

  final HiveCePersistenceDescriptor _value;

  @override
  HiveCePersistenceDescriptor call({Object? boxName}) {
    _value;
    return HiveCePersistenceDescriptor.fromTrusted(
      boxName: boxName == null ? _value.boxName : boxName as String,
    );
  }
}

final class SqlitePersistenceDescriptor extends ZfaPersistenceDescriptor
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const SqlitePersistenceDescriptor({
    this.tasksTable = 'zfa_tasks',
    this.checkpointsTable = 'zfa_task_checkpoints',
    this.idempotencyTable = 'zfa_idempotency',
    this.journalTable = 'zfa_wal_journal',
    this.outboxTable = 'zfa_sync_outbox',
  });

  const SqlitePersistenceDescriptor.fromTrusted({
    this.tasksTable = 'zfa_tasks',
    this.checkpointsTable = 'zfa_task_checkpoints',
    this.idempotencyTable = 'zfa_idempotency',
    this.journalTable = 'zfa_wal_journal',
    this.outboxTable = 'zfa_sync_outbox',
  });

  final String tasksTable;

  final String checkpointsTable;

  final String idempotencyTable;

  final String journalTable;

  final String outboxTable;

  static const SqlitePersistenceDescriptorLenses lenses =
      SqlitePersistenceDescriptorLenses();

  static const ZorphyValueDescriptor<SqlitePersistenceDescriptor> descriptor =
      _SqlitePersistenceDescriptorDescriptor._();

  static const String tasksTablePointer = '/tasksTable';

  static const String checkpointsTablePointer = '/checkpointsTable';

  static const String idempotencyTablePointer = '/idempotencyTable';

  static const String journalTablePointer = '/journalTable';

  static const String outboxTablePointer = '/outboxTable';

  SqlitePersistenceDescriptorCopyWith get copyWith =>
      _SqlitePersistenceDescriptorCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SqlitePersistenceDescriptor &&
        this.tasksTable == other.tasksTable &&
        this.checkpointsTable == other.checkpointsTable &&
        this.idempotencyTable == other.idempotencyTable &&
        this.journalTable == other.journalTable &&
        this.outboxTable == other.outboxTable;
  }

  @override
  int get hashCode => Object.hashAll([
    tasksTable,
    checkpointsTable,
    idempotencyTable,
    journalTable,
    outboxTable,
  ]);

  @override
  String toString() =>
      'SqlitePersistenceDescriptor(tasksTable: ${tasksTable}, checkpointsTable: ${checkpointsTable}, idempotencyTable: ${idempotencyTable}, journalTable: ${journalTable}, outboxTable: ${outboxTable})';

  static ZorphyBoundaryResult<SqlitePersistenceDescriptor> fromWire(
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
      return BoundaryErr<SqlitePersistenceDescriptor>(
        targetType: 'SqlitePersistenceDescriptor',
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
          'tasksTable',
          'checkpointsTable',
          'idempotencyTable',
          'journalTable',
          'outboxTable',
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
    final Object? raw_tasksTable = rawMap['tasksTable'];
    String? _tasksTable;
    if (rawMap.containsKey('tasksTable')) {
      _tasksTable = _boundaryAs<String>(
        raw_tasksTable,
        tasksTablePointer,
        violations,
      );
    }
    final Object? raw_checkpointsTable = rawMap['checkpointsTable'];
    String? _checkpointsTable;
    if (rawMap.containsKey('checkpointsTable')) {
      _checkpointsTable = _boundaryAs<String>(
        raw_checkpointsTable,
        checkpointsTablePointer,
        violations,
      );
    }
    final Object? raw_idempotencyTable = rawMap['idempotencyTable'];
    String? _idempotencyTable;
    if (rawMap.containsKey('idempotencyTable')) {
      _idempotencyTable = _boundaryAs<String>(
        raw_idempotencyTable,
        idempotencyTablePointer,
        violations,
      );
    }
    final Object? raw_journalTable = rawMap['journalTable'];
    String? _journalTable;
    if (rawMap.containsKey('journalTable')) {
      _journalTable = _boundaryAs<String>(
        raw_journalTable,
        journalTablePointer,
        violations,
      );
    }
    final Object? raw_outboxTable = rawMap['outboxTable'];
    String? _outboxTable;
    if (rawMap.containsKey('outboxTable')) {
      _outboxTable = _boundaryAs<String>(
        raw_outboxTable,
        outboxTablePointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<SqlitePersistenceDescriptor>(
        targetType: 'SqlitePersistenceDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<SqlitePersistenceDescriptor>(
      SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: rawMap.containsKey('tasksTable')
            ? _tasksTable!
            : _zorphyDefault_tasksTable(),
        checkpointsTable: rawMap.containsKey('checkpointsTable')
            ? _checkpointsTable!
            : _zorphyDefault_checkpointsTable(),
        idempotencyTable: rawMap.containsKey('idempotencyTable')
            ? _idempotencyTable!
            : _zorphyDefault_idempotencyTable(),
        journalTable: rawMap.containsKey('journalTable')
            ? _journalTable!
            : _zorphyDefault_journalTable(),
        outboxTable: rawMap.containsKey('outboxTable')
            ? _outboxTable!
            : _zorphyDefault_outboxTable(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding SqlitePersistenceDescriptor',
      );
    }
    final map = <String, Object?>{'kind': 'sqlite_persistence_descriptor'};
    map['tasksTable'] = this.tasksTable;
    map['checkpointsTable'] = this.checkpointsTable;
    map['idempotencyTable'] = this.idempotencyTable;
    map['journalTable'] = this.journalTable;
    map['outboxTable'] = this.outboxTable;
    return map;
  }

  static String _zorphyDefault_tasksTable() {
    return 'zfa_tasks';
  }

  static String _zorphyDefault_checkpointsTable() {
    return 'zfa_task_checkpoints';
  }

  static String _zorphyDefault_idempotencyTable() {
    return 'zfa_idempotency';
  }

  static String _zorphyDefault_journalTable() {
    return 'zfa_wal_journal';
  }

  static String _zorphyDefault_outboxTable() {
    return 'zfa_sync_outbox';
  }

  static ZorphyBoundaryResult<SqlitePersistenceDescriptor> fromJson(
    Map<String, dynamic> json,
  ) {
    return SqlitePersistenceDescriptor.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [SqlitePersistenceDescriptor].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<SqlitePersistenceDescriptor, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      tasksTablePointer => ZorphyLens<SqlitePersistenceDescriptor, Object?>(
        path: tasksTablePointer,
        get: (root) => root.tasksTable,
        set: (root, value) => root.copyWith(tasksTable: value as String),
      ),
      checkpointsTablePointer =>
        ZorphyLens<SqlitePersistenceDescriptor, Object?>(
          path: checkpointsTablePointer,
          get: (root) => root.checkpointsTable,
          set: (root, value) =>
              root.copyWith(checkpointsTable: value as String),
        ),
      idempotencyTablePointer =>
        ZorphyLens<SqlitePersistenceDescriptor, Object?>(
          path: idempotencyTablePointer,
          get: (root) => root.idempotencyTable,
          set: (root, value) =>
              root.copyWith(idempotencyTable: value as String),
        ),
      journalTablePointer => ZorphyLens<SqlitePersistenceDescriptor, Object?>(
        path: journalTablePointer,
        get: (root) => root.journalTable,
        set: (root, value) => root.copyWith(journalTable: value as String),
      ),
      outboxTablePointer => ZorphyLens<SqlitePersistenceDescriptor, Object?>(
        path: outboxTablePointer,
        get: (root) => root.outboxTable,
        set: (root, value) => root.copyWith(outboxTable: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class SqlitePersistenceDescriptorCopyWith {
  SqlitePersistenceDescriptor call({
    String? tasksTable,
    String? checkpointsTable,
    String? idempotencyTable,
    String? journalTable,
    String? outboxTable,
  });
}

final class _SqlitePersistenceDescriptorCopyWith
    implements SqlitePersistenceDescriptorCopyWith {
  const _SqlitePersistenceDescriptorCopyWith(this._value);

  final SqlitePersistenceDescriptor _value;

  @override
  SqlitePersistenceDescriptor call({
    Object? tasksTable,
    Object? checkpointsTable,
    Object? idempotencyTable,
    Object? journalTable,
    Object? outboxTable,
  }) {
    _value;
    return SqlitePersistenceDescriptor.fromTrusted(
      tasksTable: tasksTable == null ? _value.tasksTable : tasksTable as String,
      checkpointsTable: checkpointsTable == null
          ? _value.checkpointsTable
          : checkpointsTable as String,
      idempotencyTable: idempotencyTable == null
          ? _value.idempotencyTable
          : idempotencyTable as String,
      journalTable: journalTable == null
          ? _value.journalTable
          : journalTable as String,
      outboxTable: outboxTable == null
          ? _value.outboxTable
          : outboxTable as String,
    );
  }
}

final class FileWalPersistenceDescriptor extends ZfaPersistenceDescriptor
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const FileWalPersistenceDescriptor({
    required this.directoryPath,
    this.schemaVersion = 1,
  });

  const FileWalPersistenceDescriptor.fromTrusted({
    required this.directoryPath,
    this.schemaVersion = 1,
  });

  final String directoryPath;

  final int schemaVersion;

  static const FileWalPersistenceDescriptorLenses lenses =
      FileWalPersistenceDescriptorLenses();

  static const ZorphyValueDescriptor<FileWalPersistenceDescriptor> descriptor =
      _FileWalPersistenceDescriptorDescriptor._();

  static const String directoryPathPointer = '/directoryPath';

  static const String schemaVersionPointer = '/schemaVersion';

  FileWalPersistenceDescriptorCopyWith get copyWith =>
      _FileWalPersistenceDescriptorCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FileWalPersistenceDescriptor &&
        this.directoryPath == other.directoryPath &&
        this.schemaVersion == other.schemaVersion;
  }

  @override
  int get hashCode => Object.hashAll([directoryPath, schemaVersion]);

  @override
  String toString() =>
      'FileWalPersistenceDescriptor(directoryPath: ${directoryPath}, schemaVersion: ${schemaVersion})';

  static ZorphyBoundaryResult<FileWalPersistenceDescriptor> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    if (depth > maxDepth) {
      return BoundaryErr<FileWalPersistenceDescriptor>(
        targetType: 'FileWalPersistenceDescriptor',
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
        if (!<String>{'directoryPath', 'schemaVersion', 'kind'}.contains(key)) {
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
    final Object? raw_directoryPath = rawMap['directoryPath'];
    final String? _directoryPath = _boundaryAs<String>(
      raw_directoryPath,
      directoryPathPointer,
      violations,
    );
    final Object? raw_schemaVersion = rawMap['schemaVersion'];
    int? _schemaVersion;
    if (rawMap.containsKey('schemaVersion')) {
      _schemaVersion = _boundaryAs<int>(
        raw_schemaVersion,
        schemaVersionPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<FileWalPersistenceDescriptor>(
        targetType: 'FileWalPersistenceDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<FileWalPersistenceDescriptor>(
      FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: _directoryPath!,
        schemaVersion: rawMap.containsKey('schemaVersion')
            ? _schemaVersion!
            : _zorphyDefault_schemaVersion(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding FileWalPersistenceDescriptor',
      );
    }
    final map = <String, Object?>{'kind': 'file_wal_persistence_descriptor'};
    map['directoryPath'] = this.directoryPath;
    map['schemaVersion'] = this.schemaVersion;
    return map;
  }

  static int _zorphyDefault_schemaVersion() {
    return 1;
  }

  static ZorphyBoundaryResult<FileWalPersistenceDescriptor> fromJson(
    Map<String, dynamic> json,
  ) {
    return FileWalPersistenceDescriptor.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [FileWalPersistenceDescriptor].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<FileWalPersistenceDescriptor, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      directoryPathPointer => ZorphyLens<FileWalPersistenceDescriptor, Object?>(
        path: directoryPathPointer,
        get: (root) => root.directoryPath,
        set: (root, value) => root.copyWith(directoryPath: value as String),
      ),
      schemaVersionPointer => ZorphyLens<FileWalPersistenceDescriptor, Object?>(
        path: schemaVersionPointer,
        get: (root) => root.schemaVersion,
        set: (root, value) => root.copyWith(schemaVersion: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class FileWalPersistenceDescriptorCopyWith {
  FileWalPersistenceDescriptor call({
    String? directoryPath,
    int? schemaVersion,
  });
}

final class _FileWalPersistenceDescriptorCopyWith
    implements FileWalPersistenceDescriptorCopyWith {
  const _FileWalPersistenceDescriptorCopyWith(this._value);

  final FileWalPersistenceDescriptor _value;

  @override
  FileWalPersistenceDescriptor call({
    Object? directoryPath,
    Object? schemaVersion,
  }) {
    _value;
    return FileWalPersistenceDescriptor.fromTrusted(
      directoryPath: directoryPath == null
          ? _value.directoryPath
          : directoryPath as String,
      schemaVersion: schemaVersion == null
          ? _value.schemaVersion
          : schemaVersion as int,
    );
  }
}

class ZfaPersistenceDescriptorMockData {
  ZfaPersistenceDescriptorMockData._();

  static ZfaPersistenceDescriptor single({int seed = 0, int depth = 0}) {
    return switch (seed % 4) {
      0 => InMemoryPersistenceDescriptorMockData.single(
        seed: seed,
        depth: depth,
      ),
      1 => HiveCePersistenceDescriptorMockData.single(seed: seed, depth: depth),
      2 => SqlitePersistenceDescriptorMockData.single(seed: seed, depth: depth),
      3 => FileWalPersistenceDescriptorMockData.single(
        seed: seed,
        depth: depth,
      ),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static ZfaPersistenceDescriptor? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaPersistenceDescriptor> list({int count = 10}) {
    return List<ZfaPersistenceDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class InMemoryPersistenceDescriptorMockData {
  InMemoryPersistenceDescriptorMockData._();

  static InMemoryPersistenceDescriptor single({int seed = 0, int depth = 0}) {
    return const InMemoryPersistenceDescriptor();
  }

  static InMemoryPersistenceDescriptor? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<InMemoryPersistenceDescriptor> list({int count = 10}) {
    return List<InMemoryPersistenceDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class HiveCePersistenceDescriptorMockData {
  HiveCePersistenceDescriptorMockData._();

  static HiveCePersistenceDescriptor single({int seed = 0, int depth = 0}) {
    return HiveCePersistenceDescriptor.fromTrusted(boxName: 'boxname-${seed}');
  }

  static HiveCePersistenceDescriptor? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<HiveCePersistenceDescriptor> list({int count = 10}) {
    return List<HiveCePersistenceDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class SqlitePersistenceDescriptorMockData {
  SqlitePersistenceDescriptorMockData._();

  static SqlitePersistenceDescriptor single({int seed = 0, int depth = 0}) {
    return SqlitePersistenceDescriptor.fromTrusted(
      tasksTable: 'taskstable-${seed}',
      checkpointsTable: 'checkpointstable-${seed}',
      idempotencyTable: 'idempotencytable-${seed}',
      journalTable: 'journaltable-${seed}',
      outboxTable: 'outboxtable-${seed}',
    );
  }

  static SqlitePersistenceDescriptor? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<SqlitePersistenceDescriptor> list({int count = 10}) {
    return List<SqlitePersistenceDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class FileWalPersistenceDescriptorMockData {
  FileWalPersistenceDescriptorMockData._();

  static FileWalPersistenceDescriptor single({int seed = 0, int depth = 0}) {
    return FileWalPersistenceDescriptor.fromTrusted(
      directoryPath: 'directorypath-${seed}',
      schemaVersion: seed % 97 + 327,
    );
  }

  static FileWalPersistenceDescriptor? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<FileWalPersistenceDescriptor> list({int count = 10}) {
    return List<FileWalPersistenceDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

sealed class ZfaSingletonPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const ZfaSingletonPolicy();

  const factory ZfaSingletonPolicy.eager() = EagerSingletonPolicy.fromTrusted;

  const factory ZfaSingletonPolicy.lazy() = LazySingletonPolicy.fromTrusted;

  static ZorphyBoundaryResult<ZfaSingletonPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'eager_singleton_policy':
          return EagerSingletonPolicy.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ZfaSingletonPolicy>>(
            (value) => BoundaryOk<ZfaSingletonPolicy>(value),
            (error) => BoundaryErr<ZfaSingletonPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'lazy_singleton_policy':
          return LazySingletonPolicy.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ZfaSingletonPolicy>>(
            (value) => BoundaryOk<ZfaSingletonPolicy>(value),
            (error) => BoundaryErr<ZfaSingletonPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<ZfaSingletonPolicy>(
      targetType: 'ZfaSingletonPolicy',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected:
              'String (one of: eager_singleton_policy, lazy_singleton_policy)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
  static ZorphyBoundaryResult<ZfaSingletonPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaSingletonPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaSingletonPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaSingletonPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

final class EagerSingletonPolicy extends ZfaSingletonPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const EagerSingletonPolicy.fromTrusted();

  const EagerSingletonPolicy();

  EagerSingletonPolicyCopyWith get copyWith =>
      _EagerSingletonPolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EagerSingletonPolicy;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'EagerSingletonPolicy';

  static ZorphyBoundaryResult<EagerSingletonPolicy> fromWire(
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
      return BoundaryErr<EagerSingletonPolicy>(
        targetType: 'EagerSingletonPolicy',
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
      return BoundaryErr<EagerSingletonPolicy>(
        targetType: 'EagerSingletonPolicy',
        violations: violations,
      );
    }
    return BoundaryOk<EagerSingletonPolicy>(EagerSingletonPolicy.fromTrusted());
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding EagerSingletonPolicy',
      );
    }
    final map = <String, Object?>{'kind': 'eager_singleton_policy'};
    return map;
  }

  static ZorphyBoundaryResult<EagerSingletonPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return EagerSingletonPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [EagerSingletonPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<EagerSingletonPolicy, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class EagerSingletonPolicyCopyWith {
  EagerSingletonPolicy call();
}

final class _EagerSingletonPolicyCopyWith
    implements EagerSingletonPolicyCopyWith {
  const _EagerSingletonPolicyCopyWith(this._value);

  final EagerSingletonPolicy _value;

  @override
  EagerSingletonPolicy call() {
    _value;
    return EagerSingletonPolicy.fromTrusted();
  }
}

final class LazySingletonPolicy extends ZfaSingletonPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const LazySingletonPolicy.fromTrusted();

  const LazySingletonPolicy();

  LazySingletonPolicyCopyWith get copyWith =>
      _LazySingletonPolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LazySingletonPolicy;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'LazySingletonPolicy';

  static ZorphyBoundaryResult<LazySingletonPolicy> fromWire(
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
      return BoundaryErr<LazySingletonPolicy>(
        targetType: 'LazySingletonPolicy',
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
      return BoundaryErr<LazySingletonPolicy>(
        targetType: 'LazySingletonPolicy',
        violations: violations,
      );
    }
    return BoundaryOk<LazySingletonPolicy>(LazySingletonPolicy.fromTrusted());
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding LazySingletonPolicy',
      );
    }
    final map = <String, Object?>{'kind': 'lazy_singleton_policy'};
    return map;
  }

  static ZorphyBoundaryResult<LazySingletonPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return LazySingletonPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [LazySingletonPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<LazySingletonPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class LazySingletonPolicyCopyWith {
  LazySingletonPolicy call();
}

final class _LazySingletonPolicyCopyWith
    implements LazySingletonPolicyCopyWith {
  const _LazySingletonPolicyCopyWith(this._value);

  final LazySingletonPolicy _value;

  @override
  LazySingletonPolicy call() {
    _value;
    return LazySingletonPolicy.fromTrusted();
  }
}

class ZfaSingletonPolicyMockData {
  ZfaSingletonPolicyMockData._();

  static ZfaSingletonPolicy single({int seed = 0, int depth = 0}) {
    return switch (seed % 2) {
      0 => EagerSingletonPolicyMockData.single(seed: seed, depth: depth),
      1 => LazySingletonPolicyMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static ZfaSingletonPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaSingletonPolicy> list({int count = 10}) {
    return List<ZfaSingletonPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class EagerSingletonPolicyMockData {
  EagerSingletonPolicyMockData._();

  static EagerSingletonPolicy single({int seed = 0, int depth = 0}) {
    return const EagerSingletonPolicy();
  }

  static EagerSingletonPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<EagerSingletonPolicy> list({int count = 10}) {
    return List<EagerSingletonPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class LazySingletonPolicyMockData {
  LazySingletonPolicyMockData._();

  static LazySingletonPolicy single({int seed = 0, int depth = 0}) {
    return const LazySingletonPolicy();
  }

  static LazySingletonPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<LazySingletonPolicy> list({int count = 10}) {
    return List<LazySingletonPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

sealed class ZfaRecoveryPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const ZfaRecoveryPolicy();

  const factory ZfaRecoveryPolicy.recoverOnStartup() =
      RecoverOnStartupPolicy.fromTrusted;

  const factory ZfaRecoveryPolicy.deferRecovery() =
      DeferRecoveryPolicy.fromTrusted;

  static ZorphyBoundaryResult<ZfaRecoveryPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'recover_on_startup_policy':
          return RecoverOnStartupPolicy.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ZfaRecoveryPolicy>>(
            (value) => BoundaryOk<ZfaRecoveryPolicy>(value),
            (error) => BoundaryErr<ZfaRecoveryPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'defer_recovery_policy':
          return DeferRecoveryPolicy.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<ZfaRecoveryPolicy>>(
            (value) => BoundaryOk<ZfaRecoveryPolicy>(value),
            (error) => BoundaryErr<ZfaRecoveryPolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<ZfaRecoveryPolicy>(
      targetType: 'ZfaRecoveryPolicy',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: recover_on_startup_policy, defer_recovery_policy)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
  static ZorphyBoundaryResult<ZfaRecoveryPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaRecoveryPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaRecoveryPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaRecoveryPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

final class RecoverOnStartupPolicy extends ZfaRecoveryPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const RecoverOnStartupPolicy.fromTrusted();

  const RecoverOnStartupPolicy();

  RecoverOnStartupPolicyCopyWith get copyWith =>
      _RecoverOnStartupPolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RecoverOnStartupPolicy;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'RecoverOnStartupPolicy';

  static ZorphyBoundaryResult<RecoverOnStartupPolicy> fromWire(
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
      return BoundaryErr<RecoverOnStartupPolicy>(
        targetType: 'RecoverOnStartupPolicy',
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
      return BoundaryErr<RecoverOnStartupPolicy>(
        targetType: 'RecoverOnStartupPolicy',
        violations: violations,
      );
    }
    return BoundaryOk<RecoverOnStartupPolicy>(
      RecoverOnStartupPolicy.fromTrusted(),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding RecoverOnStartupPolicy',
      );
    }
    final map = <String, Object?>{'kind': 'recover_on_startup_policy'};
    return map;
  }

  static ZorphyBoundaryResult<RecoverOnStartupPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return RecoverOnStartupPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [RecoverOnStartupPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<RecoverOnStartupPolicy, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class RecoverOnStartupPolicyCopyWith {
  RecoverOnStartupPolicy call();
}

final class _RecoverOnStartupPolicyCopyWith
    implements RecoverOnStartupPolicyCopyWith {
  const _RecoverOnStartupPolicyCopyWith(this._value);

  final RecoverOnStartupPolicy _value;

  @override
  RecoverOnStartupPolicy call() {
    _value;
    return RecoverOnStartupPolicy.fromTrusted();
  }
}

final class DeferRecoveryPolicy extends ZfaRecoveryPolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const DeferRecoveryPolicy.fromTrusted();

  const DeferRecoveryPolicy();

  DeferRecoveryPolicyCopyWith get copyWith =>
      _DeferRecoveryPolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DeferRecoveryPolicy;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'DeferRecoveryPolicy';

  static ZorphyBoundaryResult<DeferRecoveryPolicy> fromWire(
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
      return BoundaryErr<DeferRecoveryPolicy>(
        targetType: 'DeferRecoveryPolicy',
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
      return BoundaryErr<DeferRecoveryPolicy>(
        targetType: 'DeferRecoveryPolicy',
        violations: violations,
      );
    }
    return BoundaryOk<DeferRecoveryPolicy>(DeferRecoveryPolicy.fromTrusted());
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding DeferRecoveryPolicy',
      );
    }
    final map = <String, Object?>{'kind': 'defer_recovery_policy'};
    return map;
  }

  static ZorphyBoundaryResult<DeferRecoveryPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return DeferRecoveryPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [DeferRecoveryPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<DeferRecoveryPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class DeferRecoveryPolicyCopyWith {
  DeferRecoveryPolicy call();
}

final class _DeferRecoveryPolicyCopyWith
    implements DeferRecoveryPolicyCopyWith {
  const _DeferRecoveryPolicyCopyWith(this._value);

  final DeferRecoveryPolicy _value;

  @override
  DeferRecoveryPolicy call() {
    _value;
    return DeferRecoveryPolicy.fromTrusted();
  }
}

class ZfaRecoveryPolicyMockData {
  ZfaRecoveryPolicyMockData._();

  static ZfaRecoveryPolicy single({int seed = 0, int depth = 0}) {
    return switch (seed % 2) {
      0 => RecoverOnStartupPolicyMockData.single(seed: seed, depth: depth),
      1 => DeferRecoveryPolicyMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static ZfaRecoveryPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaRecoveryPolicy> list({int count = 10}) {
    return List<ZfaRecoveryPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class RecoverOnStartupPolicyMockData {
  RecoverOnStartupPolicyMockData._();

  static RecoverOnStartupPolicy single({int seed = 0, int depth = 0}) {
    return const RecoverOnStartupPolicy();
  }

  static RecoverOnStartupPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<RecoverOnStartupPolicy> list({int count = 10}) {
    return List<RecoverOnStartupPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class DeferRecoveryPolicyMockData {
  DeferRecoveryPolicyMockData._();

  static DeferRecoveryPolicy single({int seed = 0, int depth = 0}) {
    return const DeferRecoveryPolicy();
  }

  static DeferRecoveryPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<DeferRecoveryPolicy> list({int count = 10}) {
    return List<DeferRecoveryPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaTaskRecoveryOutcome
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaTaskRecoveryOutcome({
    required this.taskId,
    required this.taskName,
    required this.durationMillis,
    this.failureWire,
  });

  ZfaTaskRecoveryOutcome.fromTrusted({
    required this.taskId,
    required this.taskName,
    required this.durationMillis,
    Map<String, Object?>? failureWire,
  }) : failureWire = failureWire == null
           ? null
           : Map<String, Object?>.unmodifiable(failureWire);

  final String taskId;

  final String taskName;

  final int durationMillis;

  final Map<String, Object?>? failureWire;

  static const ZfaTaskRecoveryOutcomeLenses lenses =
      ZfaTaskRecoveryOutcomeLenses();

  static const ZorphyValueDescriptor<ZfaTaskRecoveryOutcome> descriptor =
      _ZfaTaskRecoveryOutcomeDescriptor._();

  static const String taskIdPointer = '/taskId';

  static const String taskNamePointer = '/taskName';

  static const String durationMillisPointer = '/durationMillis';

  static const String failureWirePointer = '/failureWire';

  ZfaTaskRecoveryOutcomeCopyWith get copyWith =>
      _ZfaTaskRecoveryOutcomeCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaTaskRecoveryOutcome &&
        this.taskId == other.taskId &&
        this.taskName == other.taskName &&
        this.durationMillis == other.durationMillis &&
        ZorphyCollections.equals(this.failureWire, other.failureWire);
  }

  @override
  int get hashCode => Object.hashAll([
    taskId,
    taskName,
    durationMillis,
    ZorphyCollections.hash(failureWire),
  ]);

  @override
  String toString() =>
      'ZfaTaskRecoveryOutcome(taskId: ${taskId}, taskName: ${taskName}, durationMillis: ${durationMillis}, failureWire: ${failureWire})';

  static ZorphyBoundaryResult<ZfaTaskRecoveryOutcome> fromWire(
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
      return BoundaryErr<ZfaTaskRecoveryOutcome>(
        targetType: 'ZfaTaskRecoveryOutcome',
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
          'durationMillis',
          'failureWire',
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
    final Object? raw_durationMillis = rawMap['durationMillis'];
    final int? _durationMillis = _boundaryAs<int>(
      raw_durationMillis,
      durationMillisPointer,
      violations,
    );
    final Object? raw_failureWire = rawMap['failureWire'];
    Map<String, Object?>? _failureWire;
    if (raw_failureWire != null) {
      final map_failureWire = _boundaryObject(
        raw_failureWire,
        failureWirePointer,
        violations,
      );
      if (map_failureWire != null) {
        final decoded_failureWire = <String, Object?>{};
        for (final entry in map_failureWire.entries) {
          final path_failureWire =
              failureWirePointer +
              '/' +
              ZorphyPatchWire.pointerToken(entry.key);
          if (map_failureWire[entry.key] == null) {
            decoded_failureWire[entry.key] = null;
          } else {
            final element_failureWire = _boundaryAs<Object?>(
              map_failureWire[entry.key],
              path_failureWire,
              violations,
            );
            if (element_failureWire != null) {
              decoded_failureWire[entry.key] = element_failureWire;
            }
          }
        }
        _failureWire = decoded_failureWire;
      }
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaTaskRecoveryOutcome>(
        targetType: 'ZfaTaskRecoveryOutcome',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaTaskRecoveryOutcome>(
      ZfaTaskRecoveryOutcome.fromTrusted(
        taskId: _taskId!,
        taskName: _taskName!,
        durationMillis: _durationMillis!,
        failureWire: _failureWire,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaTaskRecoveryOutcome',
      );
    }
    final map = <String, Object?>{};
    map['taskId'] = this.taskId;
    map['taskName'] = this.taskName;
    map['durationMillis'] = this.durationMillis;
    final _failureWire = this.failureWire;
    if (_failureWire != null) {
      map['failureWire'] = _failureWire;
    }
    return map;
  }

  static ZorphyBoundaryResult<ZfaTaskRecoveryOutcome> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaTaskRecoveryOutcome.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaTaskRecoveryOutcome].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaTaskRecoveryOutcome, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      taskIdPointer => ZorphyLens<ZfaTaskRecoveryOutcome, Object?>(
        path: taskIdPointer,
        get: (root) => root.taskId,
        set: (root, value) => root.copyWith(taskId: value as String),
      ),
      taskNamePointer => ZorphyLens<ZfaTaskRecoveryOutcome, Object?>(
        path: taskNamePointer,
        get: (root) => root.taskName,
        set: (root, value) => root.copyWith(taskName: value as String),
      ),
      durationMillisPointer => ZorphyLens<ZfaTaskRecoveryOutcome, Object?>(
        path: durationMillisPointer,
        get: (root) => root.durationMillis,
        set: (root, value) => root.copyWith(durationMillis: value as int),
      ),
      failureWirePointer => ZorphyLens<ZfaTaskRecoveryOutcome, Object?>(
        path: failureWirePointer,
        get: (root) => root.failureWire,
        set: (root, value) =>
            root.copyWith(failureWire: value as Map<String, Object?>?),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaTaskRecoveryOutcomeCopyWith {
  ZfaTaskRecoveryOutcome call({
    String? taskId,
    String? taskName,
    int? durationMillis,
    Map<String, Object?>? failureWire,
  });
}

final class _ZfaTaskRecoveryOutcomeCopyWith
    implements ZfaTaskRecoveryOutcomeCopyWith {
  const _ZfaTaskRecoveryOutcomeCopyWith(this._value);

  final ZfaTaskRecoveryOutcome _value;

  @override
  ZfaTaskRecoveryOutcome call({
    Object? taskId,
    Object? taskName,
    Object? durationMillis,
    Object? failureWire = _sentinel,
  }) {
    _value;
    return ZfaTaskRecoveryOutcome.fromTrusted(
      taskId: taskId == null ? _value.taskId : taskId as String,
      taskName: taskName == null ? _value.taskName : taskName as String,
      durationMillis: durationMillis == null
          ? _value.durationMillis
          : durationMillis as int,
      failureWire: _zorphyCopyWithIdentical(failureWire, _sentinel)
          ? _value.failureWire
          : failureWire as Map<String, Object?>?,
    );
  }
}

class ZfaTaskRecoveryOutcomeMockData {
  ZfaTaskRecoveryOutcomeMockData._();

  static ZfaTaskRecoveryOutcome single({int seed = 0, int depth = 0}) {
    return ZfaTaskRecoveryOutcome.fromTrusted(
      taskId: 'taskid-${seed}',
      taskName: 'taskname-${seed}',
      durationMillis: seed % 97 + 858,
      failureWire: {},
    );
  }

  static ZfaTaskRecoveryOutcome? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaTaskRecoveryOutcome> list({int count = 10}) {
    return List<ZfaTaskRecoveryOutcome>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaDiBootstrapDescriptor
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaDiBootstrapDescriptor({
    required this.entrypoint,
    required this.singletonPolicy,
    required this.recoveryPolicy,
  });

  const ZfaDiBootstrapDescriptor.fromTrusted({
    required this.entrypoint,
    required this.singletonPolicy,
    required this.recoveryPolicy,
  });

  final String entrypoint;

  final ZfaSingletonPolicy singletonPolicy;

  final ZfaRecoveryPolicy recoveryPolicy;

  static const ZfaDiBootstrapDescriptorLenses lenses =
      ZfaDiBootstrapDescriptorLenses();

  static const ZorphyValueDescriptor<ZfaDiBootstrapDescriptor> descriptor =
      _ZfaDiBootstrapDescriptorDescriptor._();

  static const String entrypointPointer = '/entrypoint';

  static const String singletonPolicyPointer = '/singletonPolicy';

  static const String recoveryPolicyPointer = '/recoveryPolicy';

  ZfaDiBootstrapDescriptorCopyWith get copyWith =>
      _ZfaDiBootstrapDescriptorCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaDiBootstrapDescriptor &&
        this.entrypoint == other.entrypoint &&
        this.singletonPolicy == other.singletonPolicy &&
        this.recoveryPolicy == other.recoveryPolicy;
  }

  @override
  int get hashCode =>
      Object.hashAll([entrypoint, singletonPolicy, recoveryPolicy]);

  @override
  String toString() =>
      'ZfaDiBootstrapDescriptor(entrypoint: ${entrypoint}, singletonPolicy: ${singletonPolicy}, recoveryPolicy: ${recoveryPolicy})';

  static ZorphyBoundaryResult<ZfaDiBootstrapDescriptor> fromWire(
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
      return BoundaryErr<ZfaDiBootstrapDescriptor>(
        targetType: 'ZfaDiBootstrapDescriptor',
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
          'entrypoint',
          'singletonPolicy',
          'recoveryPolicy',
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
    final Object? raw_entrypoint = rawMap['entrypoint'];
    final String? _entrypoint = _boundaryAs<String>(
      raw_entrypoint,
      entrypointPointer,
      violations,
    );
    final Object? raw_singletonPolicy = rawMap['singletonPolicy'];
    ZfaSingletonPolicy? _singletonPolicy;
    final map_singletonPolicy = _boundaryObject(
      raw_singletonPolicy,
      singletonPolicyPointer,
      violations,
    );
    if (map_singletonPolicy != null) {
      ZfaSingletonPolicy.fromWire(
        map_singletonPolicy,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _singletonPolicy = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, singletonPolicyPointer),
        ),
      );
    }
    final Object? raw_recoveryPolicy = rawMap['recoveryPolicy'];
    ZfaRecoveryPolicy? _recoveryPolicy;
    final map_recoveryPolicy = _boundaryObject(
      raw_recoveryPolicy,
      recoveryPolicyPointer,
      violations,
    );
    if (map_recoveryPolicy != null) {
      ZfaRecoveryPolicy.fromWire(
        map_recoveryPolicy,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _recoveryPolicy = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, recoveryPolicyPointer),
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaDiBootstrapDescriptor>(
        targetType: 'ZfaDiBootstrapDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaDiBootstrapDescriptor>(
      ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: _entrypoint!,
        singletonPolicy: _singletonPolicy!,
        recoveryPolicy: _recoveryPolicy!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaDiBootstrapDescriptor',
      );
    }
    final map = <String, Object?>{};
    map['entrypoint'] = this.entrypoint;
    map['singletonPolicy'] = this.singletonPolicy.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    map['recoveryPolicy'] = this.recoveryPolicy.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    return map;
  }

  static ZorphyBoundaryResult<ZfaDiBootstrapDescriptor> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaDiBootstrapDescriptor.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaDiBootstrapDescriptor].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaDiBootstrapDescriptor, Object?>? resolvePath(
    String pointer,
  ) {
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/singletonPolicy/')) {
        final nested = ZfaSingletonPolicy.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaDiBootstrapDescriptor, ZfaSingletonPolicy>(
          path: singletonPolicyPointer,
          get: (root) => root.singletonPolicy,
          set: (root, value) => root.copyWith(singletonPolicy: value),
        ).then(nested);
      }
      if (pointer.startsWith('/recoveryPolicy/')) {
        final nested = ZfaRecoveryPolicy.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaDiBootstrapDescriptor, ZfaRecoveryPolicy>(
          path: recoveryPolicyPointer,
          get: (root) => root.recoveryPolicy,
          set: (root, value) => root.copyWith(recoveryPolicy: value),
        ).then(nested);
      }
    }
    return switch (pointer) {
      entrypointPointer => ZorphyLens<ZfaDiBootstrapDescriptor, Object?>(
        path: entrypointPointer,
        get: (root) => root.entrypoint,
        set: (root, value) => root.copyWith(entrypoint: value as String),
      ),
      singletonPolicyPointer => ZorphyLens<ZfaDiBootstrapDescriptor, Object?>(
        path: singletonPolicyPointer,
        get: (root) => root.singletonPolicy,
        set: (root, value) =>
            root.copyWith(singletonPolicy: value as ZfaSingletonPolicy),
      ),
      recoveryPolicyPointer => ZorphyLens<ZfaDiBootstrapDescriptor, Object?>(
        path: recoveryPolicyPointer,
        get: (root) => root.recoveryPolicy,
        set: (root, value) =>
            root.copyWith(recoveryPolicy: value as ZfaRecoveryPolicy),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaDiBootstrapDescriptorCopyWith {
  ZfaDiBootstrapDescriptor call({
    String? entrypoint,
    ZfaSingletonPolicy? singletonPolicy,
    ZfaRecoveryPolicy? recoveryPolicy,
  });
}

final class _ZfaDiBootstrapDescriptorCopyWith
    implements ZfaDiBootstrapDescriptorCopyWith {
  const _ZfaDiBootstrapDescriptorCopyWith(this._value);

  final ZfaDiBootstrapDescriptor _value;

  @override
  ZfaDiBootstrapDescriptor call({
    Object? entrypoint,
    Object? singletonPolicy,
    Object? recoveryPolicy,
  }) {
    _value;
    return ZfaDiBootstrapDescriptor.fromTrusted(
      entrypoint: entrypoint == null ? _value.entrypoint : entrypoint as String,
      singletonPolicy: singletonPolicy == null
          ? _value.singletonPolicy
          : singletonPolicy as ZfaSingletonPolicy,
      recoveryPolicy: recoveryPolicy == null
          ? _value.recoveryPolicy
          : recoveryPolicy as ZfaRecoveryPolicy,
    );
  }
}

class ZfaDiBootstrapDescriptorMockData {
  ZfaDiBootstrapDescriptorMockData._();

  static ZfaDiBootstrapDescriptor single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'ZfaDiBootstrapDescriptorMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return ZfaDiBootstrapDescriptor.fromTrusted(
      entrypoint: 'entrypoint-${seed}',
      singletonPolicy: ZfaSingletonPolicyMockData.single(
        seed: seed,
        depth: depth + 1,
      ),
      recoveryPolicy: ZfaRecoveryPolicyMockData.single(
        seed: seed,
        depth: depth + 1,
      ),
    );
  }

  static ZfaDiBootstrapDescriptor? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaDiBootstrapDescriptor> list({int count = 10}) {
    return List<ZfaDiBootstrapDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaTestingContract
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaTestingContract({
    this.injectFakes = true,
    this.deterministicClock = true,
  });

  const ZfaTestingContract.fromTrusted({
    this.injectFakes = true,
    this.deterministicClock = true,
  });

  final bool injectFakes;

  final bool deterministicClock;

  static const ZfaTestingContractLenses lenses = ZfaTestingContractLenses();

  static const ZorphyValueDescriptor<ZfaTestingContract> descriptor =
      _ZfaTestingContractDescriptor._();

  static const String injectFakesPointer = '/injectFakes';

  static const String deterministicClockPointer = '/deterministicClock';

  ZfaTestingContractCopyWith get copyWith => _ZfaTestingContractCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaTestingContract &&
        this.injectFakes == other.injectFakes &&
        this.deterministicClock == other.deterministicClock;
  }

  @override
  int get hashCode => Object.hashAll([injectFakes, deterministicClock]);

  @override
  String toString() =>
      'ZfaTestingContract(injectFakes: ${injectFakes}, deterministicClock: ${deterministicClock})';

  static ZorphyBoundaryResult<ZfaTestingContract> fromWire(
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
      return BoundaryErr<ZfaTestingContract>(
        targetType: 'ZfaTestingContract',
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
        if (!<String>{'injectFakes', 'deterministicClock'}.contains(key)) {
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
    final Object? raw_injectFakes = rawMap['injectFakes'];
    bool? _injectFakes;
    if (rawMap.containsKey('injectFakes')) {
      _injectFakes = _boundaryAs<bool>(
        raw_injectFakes,
        injectFakesPointer,
        violations,
      );
    }
    final Object? raw_deterministicClock = rawMap['deterministicClock'];
    bool? _deterministicClock;
    if (rawMap.containsKey('deterministicClock')) {
      _deterministicClock = _boundaryAs<bool>(
        raw_deterministicClock,
        deterministicClockPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaTestingContract>(
        targetType: 'ZfaTestingContract',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaTestingContract>(
      ZfaTestingContract.fromTrusted(
        injectFakes: rawMap.containsKey('injectFakes')
            ? _injectFakes!
            : _zorphyDefault_injectFakes(),
        deterministicClock: rawMap.containsKey('deterministicClock')
            ? _deterministicClock!
            : _zorphyDefault_deterministicClock(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaTestingContract',
      );
    }
    final map = <String, Object?>{};
    map['injectFakes'] = this.injectFakes;
    map['deterministicClock'] = this.deterministicClock;
    return map;
  }

  static bool _zorphyDefault_injectFakes() {
    return true;
  }

  static bool _zorphyDefault_deterministicClock() {
    return true;
  }

  static ZorphyBoundaryResult<ZfaTestingContract> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaTestingContract.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaTestingContract].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaTestingContract, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      injectFakesPointer => ZorphyLens<ZfaTestingContract, Object?>(
        path: injectFakesPointer,
        get: (root) => root.injectFakes,
        set: (root, value) => root.copyWith(injectFakes: value as bool),
      ),
      deterministicClockPointer => ZorphyLens<ZfaTestingContract, Object?>(
        path: deterministicClockPointer,
        get: (root) => root.deterministicClock,
        set: (root, value) => root.copyWith(deterministicClock: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaTestingContractCopyWith {
  ZfaTestingContract call({bool? injectFakes, bool? deterministicClock});
}

final class _ZfaTestingContractCopyWith implements ZfaTestingContractCopyWith {
  const _ZfaTestingContractCopyWith(this._value);

  final ZfaTestingContract _value;

  @override
  ZfaTestingContract call({Object? injectFakes, Object? deterministicClock}) {
    _value;
    return ZfaTestingContract.fromTrusted(
      injectFakes: injectFakes == null
          ? _value.injectFakes
          : injectFakes as bool,
      deterministicClock: deterministicClock == null
          ? _value.deterministicClock
          : deterministicClock as bool,
    );
  }
}

class ZfaTestingContractMockData {
  ZfaTestingContractMockData._();

  static ZfaTestingContract single({int seed = 0, int depth = 0}) {
    return ZfaTestingContract.fromTrusted(
      injectFakes: (seed + 77) % 2 == 0,
      deterministicClock: seed.isEven,
    );
  }

  static ZfaTestingContract? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaTestingContract> list({int count = 10}) {
    return List<ZfaTestingContract>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaWidgetBridgeDescriptor
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaWidgetBridgeDescriptor({
    required this.mountPoint,
    this.hotReload = true,
  });

  const ZfaWidgetBridgeDescriptor.fromTrusted({
    required this.mountPoint,
    this.hotReload = true,
  });

  final String mountPoint;

  final bool hotReload;

  static const ZfaWidgetBridgeDescriptorLenses lenses =
      ZfaWidgetBridgeDescriptorLenses();

  static const ZorphyValueDescriptor<ZfaWidgetBridgeDescriptor> descriptor =
      _ZfaWidgetBridgeDescriptorDescriptor._();

  static const String mountPointPointer = '/mountPoint';

  static const String hotReloadPointer = '/hotReload';

  ZfaWidgetBridgeDescriptorCopyWith get copyWith =>
      _ZfaWidgetBridgeDescriptorCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaWidgetBridgeDescriptor &&
        this.mountPoint == other.mountPoint &&
        this.hotReload == other.hotReload;
  }

  @override
  int get hashCode => Object.hashAll([mountPoint, hotReload]);

  @override
  String toString() =>
      'ZfaWidgetBridgeDescriptor(mountPoint: ${mountPoint}, hotReload: ${hotReload})';

  static ZorphyBoundaryResult<ZfaWidgetBridgeDescriptor> fromWire(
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
      return BoundaryErr<ZfaWidgetBridgeDescriptor>(
        targetType: 'ZfaWidgetBridgeDescriptor',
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
        if (!<String>{'mountPoint', 'hotReload'}.contains(key)) {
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
    final Object? raw_mountPoint = rawMap['mountPoint'];
    final String? _mountPoint = _boundaryAs<String>(
      raw_mountPoint,
      mountPointPointer,
      violations,
    );
    final Object? raw_hotReload = rawMap['hotReload'];
    bool? _hotReload;
    if (rawMap.containsKey('hotReload')) {
      _hotReload = _boundaryAs<bool>(
        raw_hotReload,
        hotReloadPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaWidgetBridgeDescriptor>(
        targetType: 'ZfaWidgetBridgeDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaWidgetBridgeDescriptor>(
      ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: _mountPoint!,
        hotReload: rawMap.containsKey('hotReload')
            ? _hotReload!
            : _zorphyDefault_hotReload(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaWidgetBridgeDescriptor',
      );
    }
    final map = <String, Object?>{};
    map['mountPoint'] = this.mountPoint;
    map['hotReload'] = this.hotReload;
    return map;
  }

  static bool _zorphyDefault_hotReload() {
    return true;
  }

  static ZorphyBoundaryResult<ZfaWidgetBridgeDescriptor> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaWidgetBridgeDescriptor.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaWidgetBridgeDescriptor].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaWidgetBridgeDescriptor, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      mountPointPointer => ZorphyLens<ZfaWidgetBridgeDescriptor, Object?>(
        path: mountPointPointer,
        get: (root) => root.mountPoint,
        set: (root, value) => root.copyWith(mountPoint: value as String),
      ),
      hotReloadPointer => ZorphyLens<ZfaWidgetBridgeDescriptor, Object?>(
        path: hotReloadPointer,
        get: (root) => root.hotReload,
        set: (root, value) => root.copyWith(hotReload: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaWidgetBridgeDescriptorCopyWith {
  ZfaWidgetBridgeDescriptor call({String? mountPoint, bool? hotReload});
}

final class _ZfaWidgetBridgeDescriptorCopyWith
    implements ZfaWidgetBridgeDescriptorCopyWith {
  const _ZfaWidgetBridgeDescriptorCopyWith(this._value);

  final ZfaWidgetBridgeDescriptor _value;

  @override
  ZfaWidgetBridgeDescriptor call({Object? mountPoint, Object? hotReload}) {
    _value;
    return ZfaWidgetBridgeDescriptor.fromTrusted(
      mountPoint: mountPoint == null ? _value.mountPoint : mountPoint as String,
      hotReload: hotReload == null ? _value.hotReload : hotReload as bool,
    );
  }
}

class ZfaWidgetBridgeDescriptorMockData {
  ZfaWidgetBridgeDescriptorMockData._();

  static ZfaWidgetBridgeDescriptor single({int seed = 0, int depth = 0}) {
    return ZfaWidgetBridgeDescriptor.fromTrusted(
      mountPoint: 'mountpoint-${seed}',
      hotReload: seed.isEven,
    );
  }

  static ZfaWidgetBridgeDescriptor? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaWidgetBridgeDescriptor> list({int count = 10}) {
    return List<ZfaWidgetBridgeDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaLayerSpec
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  ZfaLayerSpec.fromTrusted({
    required List<String> publicExports,
    required this.persistence,
    required List<ZfaCapabilityDescriptor> capabilities,
    required this.links,
    required this.diContract,
    required this.testingContract,
    required this.flutterBridge,
  }) : publicExports = List<String>.unmodifiable(publicExports),
       capabilities = List<ZfaCapabilityDescriptor>.unmodifiable(capabilities);

  final List<String> publicExports;

  final ZfaPersistenceDescriptor persistence;

  final List<ZfaCapabilityDescriptor> capabilities;

  final ZfaLinkDescriptor links;

  final ZfaDiBootstrapDescriptor diContract;

  final ZfaTestingContract testingContract;

  final ZfaWidgetBridgeDescriptor flutterBridge;

  static const ZfaLayerSpecLenses lenses = ZfaLayerSpecLenses();

  static const ZorphyValueDescriptor<ZfaLayerSpec> descriptor =
      _ZfaLayerSpecDescriptor._();

  static const String publicExportsPointer = '/publicExports';

  static const String persistencePointer = '/persistence';

  static const String capabilitiesPointer = '/capabilities';

  static const String linksPointer = '/links';

  static const String diContractPointer = '/diContract';

  static const String testingContractPointer = '/testingContract';

  static const String flutterBridgePointer = '/flutterBridge';

  ZfaLayerSpecCopyWith get copyWith => _ZfaLayerSpecCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaLayerSpec &&
        ZorphyCollections.equals(this.publicExports, other.publicExports) &&
        this.persistence == other.persistence &&
        ZorphyCollections.equals(this.capabilities, other.capabilities) &&
        this.links == other.links &&
        this.diContract == other.diContract &&
        this.testingContract == other.testingContract &&
        this.flutterBridge == other.flutterBridge;
  }

  @override
  int get hashCode => Object.hashAll([
    ZorphyCollections.hash(publicExports),
    persistence,
    ZorphyCollections.hash(capabilities),
    links,
    diContract,
    testingContract,
    flutterBridge,
  ]);

  @override
  String toString() =>
      'ZfaLayerSpec(publicExports: ${publicExports}, persistence: ${persistence}, capabilities: ${capabilities}, links: ${links}, diContract: ${diContract}, testingContract: ${testingContract}, flutterBridge: ${flutterBridge})';

  static ZorphyBoundaryResult<ZfaLayerSpec> fromWire(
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
      return BoundaryErr<ZfaLayerSpec>(
        targetType: 'ZfaLayerSpec',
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
          'publicExports',
          'persistence',
          'capabilities',
          'links',
          'diContract',
          'testingContract',
          'flutterBridge',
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
    final Object? raw_publicExports = rawMap['publicExports'];
    List<String>? _publicExports;
    final list_publicExports = _boundaryList(
      raw_publicExports,
      publicExportsPointer,
      violations,
    );
    if (list_publicExports != null) {
      final decoded_publicExports = <String>[];
      for (var i = 0; i < list_publicExports.length; i++) {
        final path_publicExports = publicExportsPointer + '[$i]';
        final element_publicExports = _boundaryAs<String>(
          list_publicExports[i],
          path_publicExports,
          violations,
        );
        if (element_publicExports != null) {
          decoded_publicExports.add(element_publicExports);
        }
      }
      _publicExports = decoded_publicExports;
    }
    final Object? raw_persistence = rawMap['persistence'];
    ZfaPersistenceDescriptor? _persistence;
    final map_persistence = _boundaryObject(
      raw_persistence,
      persistencePointer,
      violations,
    );
    if (map_persistence != null) {
      ZfaPersistenceDescriptor.fromWire(
        map_persistence,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _persistence = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, persistencePointer),
        ),
      );
    }
    final Object? raw_capabilities = rawMap['capabilities'];
    List<ZfaCapabilityDescriptor>? _capabilities;
    final list_capabilities = _boundaryList(
      raw_capabilities,
      capabilitiesPointer,
      violations,
    );
    if (list_capabilities != null) {
      final decoded_capabilities = <ZfaCapabilityDescriptor>[];
      for (var i = 0; i < list_capabilities.length; i++) {
        final path_capabilities = capabilitiesPointer + '[$i]';
        final element_capabilities =
            ZorphyPatchWire.enumByName<ZfaCapabilityDescriptor>(
              ZfaCapabilityDescriptor.values,
              list_capabilities[i],
              path_capabilities,
              violations,
            );
        if (element_capabilities != null) {
          decoded_capabilities.add(element_capabilities);
        }
      }
      _capabilities = decoded_capabilities;
    }
    final Object? raw_links = rawMap['links'];
    final ZfaLinkDescriptor? _links =
        ZorphyPatchWire.enumByName<ZfaLinkDescriptor>(
          ZfaLinkDescriptor.values,
          raw_links,
          linksPointer,
          violations,
        );
    final Object? raw_diContract = rawMap['diContract'];
    ZfaDiBootstrapDescriptor? _diContract;
    final map_diContract = _boundaryObject(
      raw_diContract,
      diContractPointer,
      violations,
    );
    if (map_diContract != null) {
      ZfaDiBootstrapDescriptor.fromWire(
        map_diContract,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _diContract = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, diContractPointer),
        ),
      );
    }
    final Object? raw_testingContract = rawMap['testingContract'];
    ZfaTestingContract? _testingContract;
    final map_testingContract = _boundaryObject(
      raw_testingContract,
      testingContractPointer,
      violations,
    );
    if (map_testingContract != null) {
      ZfaTestingContract.fromWire(
        map_testingContract,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _testingContract = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, testingContractPointer),
        ),
      );
    }
    final Object? raw_flutterBridge = rawMap['flutterBridge'];
    ZfaWidgetBridgeDescriptor? _flutterBridge;
    final map_flutterBridge = _boundaryObject(
      raw_flutterBridge,
      flutterBridgePointer,
      violations,
    );
    if (map_flutterBridge != null) {
      ZfaWidgetBridgeDescriptor.fromWire(
        map_flutterBridge,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _flutterBridge = value;
        },
        (error) => violations.addAll(
          _boundaryPrefix(error.violations, flutterBridgePointer),
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaLayerSpec>(
        targetType: 'ZfaLayerSpec',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaLayerSpec>(
      ZfaLayerSpec.fromTrusted(
        publicExports: _publicExports!,
        persistence: _persistence!,
        capabilities: _capabilities!,
        links: _links!,
        diContract: _diContract!,
        testingContract: _testingContract!,
        flutterBridge: _flutterBridge!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaLayerSpec',
      );
    }
    final map = <String, Object?>{};
    map['publicExports'] = this.publicExports;
    map['persistence'] = this.persistence.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    map['capabilities'] = this.capabilities.map((e) => e.name).toList();
    map['links'] = this.links.name;
    map['diContract'] = this.diContract.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    map['testingContract'] = this.testingContract.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    map['flutterBridge'] = this.flutterBridge.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    return map;
  }

  static ZorphyBoundaryResult<ZfaLayerSpec> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaLayerSpec.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaLayerSpec].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaLayerSpec, Object?>? resolvePath(String pointer) {
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/persistence/')) {
        final nested = ZfaPersistenceDescriptor.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaLayerSpec, ZfaPersistenceDescriptor>(
          path: persistencePointer,
          get: (root) => root.persistence,
          set: (root, value) => root.copyWith(persistence: value),
        ).then(nested);
      }
      if (pointer.startsWith('/diContract/')) {
        final nested = ZfaDiBootstrapDescriptor.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaLayerSpec, ZfaDiBootstrapDescriptor>(
          path: diContractPointer,
          get: (root) => root.diContract,
          set: (root, value) => root.copyWith(diContract: value),
        ).then(nested);
      }
      if (pointer.startsWith('/testingContract/')) {
        final nested = ZfaTestingContract.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaLayerSpec, ZfaTestingContract>(
          path: testingContractPointer,
          get: (root) => root.testingContract,
          set: (root, value) => root.copyWith(testingContract: value),
        ).then(nested);
      }
      if (pointer.startsWith('/flutterBridge/')) {
        final nested = ZfaWidgetBridgeDescriptor.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaLayerSpec, ZfaWidgetBridgeDescriptor>(
          path: flutterBridgePointer,
          get: (root) => root.flutterBridge,
          set: (root, value) => root.copyWith(flutterBridge: value),
        ).then(nested);
      }
    }
    return switch (pointer) {
      publicExportsPointer => ZorphyLens<ZfaLayerSpec, Object?>(
        path: publicExportsPointer,
        get: (root) => root.publicExports,
        set: (root, value) =>
            root.copyWith(publicExports: value as List<String>),
      ),
      persistencePointer => ZorphyLens<ZfaLayerSpec, Object?>(
        path: persistencePointer,
        get: (root) => root.persistence,
        set: (root, value) =>
            root.copyWith(persistence: value as ZfaPersistenceDescriptor),
      ),
      capabilitiesPointer => ZorphyLens<ZfaLayerSpec, Object?>(
        path: capabilitiesPointer,
        get: (root) => root.capabilities,
        set: (root, value) =>
            root.copyWith(capabilities: value as List<ZfaCapabilityDescriptor>),
      ),
      linksPointer => ZorphyLens<ZfaLayerSpec, Object?>(
        path: linksPointer,
        get: (root) => root.links,
        set: (root, value) => root.copyWith(links: value as ZfaLinkDescriptor),
      ),
      diContractPointer => ZorphyLens<ZfaLayerSpec, Object?>(
        path: diContractPointer,
        get: (root) => root.diContract,
        set: (root, value) =>
            root.copyWith(diContract: value as ZfaDiBootstrapDescriptor),
      ),
      testingContractPointer => ZorphyLens<ZfaLayerSpec, Object?>(
        path: testingContractPointer,
        get: (root) => root.testingContract,
        set: (root, value) =>
            root.copyWith(testingContract: value as ZfaTestingContract),
      ),
      flutterBridgePointer => ZorphyLens<ZfaLayerSpec, Object?>(
        path: flutterBridgePointer,
        get: (root) => root.flutterBridge,
        set: (root, value) =>
            root.copyWith(flutterBridge: value as ZfaWidgetBridgeDescriptor),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaLayerSpecCopyWith {
  ZfaLayerSpec call({
    List<String>? publicExports,
    ZfaPersistenceDescriptor? persistence,
    List<ZfaCapabilityDescriptor>? capabilities,
    ZfaLinkDescriptor? links,
    ZfaDiBootstrapDescriptor? diContract,
    ZfaTestingContract? testingContract,
    ZfaWidgetBridgeDescriptor? flutterBridge,
  });
}

final class _ZfaLayerSpecCopyWith implements ZfaLayerSpecCopyWith {
  const _ZfaLayerSpecCopyWith(this._value);

  final ZfaLayerSpec _value;

  @override
  ZfaLayerSpec call({
    Object? publicExports,
    Object? persistence,
    Object? capabilities,
    Object? links,
    Object? diContract,
    Object? testingContract,
    Object? flutterBridge,
  }) {
    _value;
    return ZfaLayerSpec.fromTrusted(
      publicExports: publicExports == null
          ? _value.publicExports
          : publicExports as List<String>,
      persistence: persistence == null
          ? _value.persistence
          : persistence as ZfaPersistenceDescriptor,
      capabilities: capabilities == null
          ? _value.capabilities
          : capabilities as List<ZfaCapabilityDescriptor>,
      links: links == null ? _value.links : links as ZfaLinkDescriptor,
      diContract: diContract == null
          ? _value.diContract
          : diContract as ZfaDiBootstrapDescriptor,
      testingContract: testingContract == null
          ? _value.testingContract
          : testingContract as ZfaTestingContract,
      flutterBridge: flutterBridge == null
          ? _value.flutterBridge
          : flutterBridge as ZfaWidgetBridgeDescriptor,
    );
  }
}

class ZfaLayerSpecMockData {
  ZfaLayerSpecMockData._();

  static ZfaLayerSpec single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'ZfaLayerSpecMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return ZfaLayerSpec.fromTrusted(
      publicExports: ['publicexports-${seed}'],
      persistence: ZfaPersistenceDescriptorMockData.single(
        seed: seed,
        depth: depth + 1,
      ),
      capabilities: [
        ZfaCapabilityDescriptor.values[seed %
            ZfaCapabilityDescriptor.values.length],
      ],
      links: ZfaLinkDescriptor.values[seed % ZfaLinkDescriptor.values.length],
      diContract: ZfaDiBootstrapDescriptorMockData.single(
        seed: seed,
        depth: depth + 1,
      ),
      testingContract: ZfaTestingContractMockData.single(
        seed: seed,
        depth: depth + 1,
      ),
      flutterBridge: ZfaWidgetBridgeDescriptorMockData.single(
        seed: seed,
        depth: depth + 1,
      ),
    );
  }

  static ZfaLayerSpec? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaLayerSpec> list({int count = 10}) {
    return List<ZfaLayerSpec>.generate(count, (index) => single(seed: index));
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

/// Typed lenses over [HiveCePersistenceDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `HiveCePersistenceDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class HiveCePersistenceDescriptorLenses {
  const HiveCePersistenceDescriptorLenses();

  ZorphyLens<HiveCePersistenceDescriptor, String> get boxName =>
      const ZorphyLens<HiveCePersistenceDescriptor, String>(
        path: HiveCePersistenceDescriptor.boxNamePointer,
        get: _getBoxName,
        set: _setBoxName,
      );

  static String _getBoxName(HiveCePersistenceDescriptor root) => root.boxName;

  static HiveCePersistenceDescriptor _setBoxName(
    HiveCePersistenceDescriptor root,
    String value,
  ) => root.copyWith(boxName: value);
}

/// Typed lenses over [SqlitePersistenceDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `SqlitePersistenceDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class SqlitePersistenceDescriptorLenses {
  const SqlitePersistenceDescriptorLenses();

  ZorphyLens<SqlitePersistenceDescriptor, String> get tasksTable =>
      const ZorphyLens<SqlitePersistenceDescriptor, String>(
        path: SqlitePersistenceDescriptor.tasksTablePointer,
        get: _getTasksTable,
        set: _setTasksTable,
      );

  static String _getTasksTable(SqlitePersistenceDescriptor root) =>
      root.tasksTable;

  static SqlitePersistenceDescriptor _setTasksTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(tasksTable: value);

  ZorphyLens<SqlitePersistenceDescriptor, String> get checkpointsTable =>
      const ZorphyLens<SqlitePersistenceDescriptor, String>(
        path: SqlitePersistenceDescriptor.checkpointsTablePointer,
        get: _getCheckpointsTable,
        set: _setCheckpointsTable,
      );

  static String _getCheckpointsTable(SqlitePersistenceDescriptor root) =>
      root.checkpointsTable;

  static SqlitePersistenceDescriptor _setCheckpointsTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(checkpointsTable: value);

  ZorphyLens<SqlitePersistenceDescriptor, String> get idempotencyTable =>
      const ZorphyLens<SqlitePersistenceDescriptor, String>(
        path: SqlitePersistenceDescriptor.idempotencyTablePointer,
        get: _getIdempotencyTable,
        set: _setIdempotencyTable,
      );

  static String _getIdempotencyTable(SqlitePersistenceDescriptor root) =>
      root.idempotencyTable;

  static SqlitePersistenceDescriptor _setIdempotencyTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(idempotencyTable: value);

  ZorphyLens<SqlitePersistenceDescriptor, String> get journalTable =>
      const ZorphyLens<SqlitePersistenceDescriptor, String>(
        path: SqlitePersistenceDescriptor.journalTablePointer,
        get: _getJournalTable,
        set: _setJournalTable,
      );

  static String _getJournalTable(SqlitePersistenceDescriptor root) =>
      root.journalTable;

  static SqlitePersistenceDescriptor _setJournalTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(journalTable: value);

  ZorphyLens<SqlitePersistenceDescriptor, String> get outboxTable =>
      const ZorphyLens<SqlitePersistenceDescriptor, String>(
        path: SqlitePersistenceDescriptor.outboxTablePointer,
        get: _getOutboxTable,
        set: _setOutboxTable,
      );

  static String _getOutboxTable(SqlitePersistenceDescriptor root) =>
      root.outboxTable;

  static SqlitePersistenceDescriptor _setOutboxTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(outboxTable: value);
}

/// Typed lenses over [FileWalPersistenceDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `FileWalPersistenceDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class FileWalPersistenceDescriptorLenses {
  const FileWalPersistenceDescriptorLenses();

  ZorphyLens<FileWalPersistenceDescriptor, String> get directoryPath =>
      const ZorphyLens<FileWalPersistenceDescriptor, String>(
        path: FileWalPersistenceDescriptor.directoryPathPointer,
        get: _getDirectoryPath,
        set: _setDirectoryPath,
      );

  static String _getDirectoryPath(FileWalPersistenceDescriptor root) =>
      root.directoryPath;

  static FileWalPersistenceDescriptor _setDirectoryPath(
    FileWalPersistenceDescriptor root,
    String value,
  ) => root.copyWith(directoryPath: value);

  ZorphyLens<FileWalPersistenceDescriptor, int> get schemaVersion =>
      const ZorphyLens<FileWalPersistenceDescriptor, int>(
        path: FileWalPersistenceDescriptor.schemaVersionPointer,
        get: _getSchemaVersion,
        set: _setSchemaVersion,
      );

  static int _getSchemaVersion(FileWalPersistenceDescriptor root) =>
      root.schemaVersion;

  static FileWalPersistenceDescriptor _setSchemaVersion(
    FileWalPersistenceDescriptor root,
    int value,
  ) => root.copyWith(schemaVersion: value);
}

/// Typed lenses over [ZfaTaskRecoveryOutcome] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaTaskRecoveryOutcome.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaTaskRecoveryOutcomeLenses {
  const ZfaTaskRecoveryOutcomeLenses();

  ZorphyLens<ZfaTaskRecoveryOutcome, String> get taskId =>
      const ZorphyLens<ZfaTaskRecoveryOutcome, String>(
        path: ZfaTaskRecoveryOutcome.taskIdPointer,
        get: _getTaskId,
        set: _setTaskId,
      );

  static String _getTaskId(ZfaTaskRecoveryOutcome root) => root.taskId;

  static ZfaTaskRecoveryOutcome _setTaskId(
    ZfaTaskRecoveryOutcome root,
    String value,
  ) => root.copyWith(taskId: value);

  ZorphyLens<ZfaTaskRecoveryOutcome, String> get taskName =>
      const ZorphyLens<ZfaTaskRecoveryOutcome, String>(
        path: ZfaTaskRecoveryOutcome.taskNamePointer,
        get: _getTaskName,
        set: _setTaskName,
      );

  static String _getTaskName(ZfaTaskRecoveryOutcome root) => root.taskName;

  static ZfaTaskRecoveryOutcome _setTaskName(
    ZfaTaskRecoveryOutcome root,
    String value,
  ) => root.copyWith(taskName: value);

  ZorphyLens<ZfaTaskRecoveryOutcome, int> get durationMillis =>
      const ZorphyLens<ZfaTaskRecoveryOutcome, int>(
        path: ZfaTaskRecoveryOutcome.durationMillisPointer,
        get: _getDurationMillis,
        set: _setDurationMillis,
      );

  static int _getDurationMillis(ZfaTaskRecoveryOutcome root) =>
      root.durationMillis;

  static ZfaTaskRecoveryOutcome _setDurationMillis(
    ZfaTaskRecoveryOutcome root,
    int value,
  ) => root.copyWith(durationMillis: value);

  ZorphyLens<ZfaTaskRecoveryOutcome, Map<String, Object?>?> get failureWire =>
      const ZorphyLens<ZfaTaskRecoveryOutcome, Map<String, Object?>?>(
        path: ZfaTaskRecoveryOutcome.failureWirePointer,
        get: _getFailureWire,
        set: _setFailureWire,
      );

  static Map<String, Object?>? _getFailureWire(ZfaTaskRecoveryOutcome root) =>
      root.failureWire;

  static ZfaTaskRecoveryOutcome _setFailureWire(
    ZfaTaskRecoveryOutcome root,
    Map<String, Object?>? value,
  ) => root.copyWith(failureWire: value);
}

/// Typed lenses over [ZfaDiBootstrapDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaDiBootstrapDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaDiBootstrapDescriptorLenses {
  const ZfaDiBootstrapDescriptorLenses();

  ZorphyLens<ZfaDiBootstrapDescriptor, String> get entrypoint =>
      const ZorphyLens<ZfaDiBootstrapDescriptor, String>(
        path: ZfaDiBootstrapDescriptor.entrypointPointer,
        get: _getEntrypoint,
        set: _setEntrypoint,
      );

  static String _getEntrypoint(ZfaDiBootstrapDescriptor root) =>
      root.entrypoint;

  static ZfaDiBootstrapDescriptor _setEntrypoint(
    ZfaDiBootstrapDescriptor root,
    String value,
  ) => root.copyWith(entrypoint: value);

  ZorphyLens<ZfaDiBootstrapDescriptor, ZfaSingletonPolicy>
  get singletonPolicy =>
      const ZorphyLens<ZfaDiBootstrapDescriptor, ZfaSingletonPolicy>(
        path: ZfaDiBootstrapDescriptor.singletonPolicyPointer,
        get: _getSingletonPolicy,
        set: _setSingletonPolicy,
      );

  static ZfaSingletonPolicy _getSingletonPolicy(
    ZfaDiBootstrapDescriptor root,
  ) => root.singletonPolicy;

  static ZfaDiBootstrapDescriptor _setSingletonPolicy(
    ZfaDiBootstrapDescriptor root,
    ZfaSingletonPolicy value,
  ) => root.copyWith(singletonPolicy: value);

  ZorphyLens<ZfaDiBootstrapDescriptor, ZfaRecoveryPolicy> get recoveryPolicy =>
      const ZorphyLens<ZfaDiBootstrapDescriptor, ZfaRecoveryPolicy>(
        path: ZfaDiBootstrapDescriptor.recoveryPolicyPointer,
        get: _getRecoveryPolicy,
        set: _setRecoveryPolicy,
      );

  static ZfaRecoveryPolicy _getRecoveryPolicy(ZfaDiBootstrapDescriptor root) =>
      root.recoveryPolicy;

  static ZfaDiBootstrapDescriptor _setRecoveryPolicy(
    ZfaDiBootstrapDescriptor root,
    ZfaRecoveryPolicy value,
  ) => root.copyWith(recoveryPolicy: value);
}

/// Typed lenses over [ZfaTestingContract] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaTestingContract.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaTestingContractLenses {
  const ZfaTestingContractLenses();

  ZorphyLens<ZfaTestingContract, bool> get injectFakes =>
      const ZorphyLens<ZfaTestingContract, bool>(
        path: ZfaTestingContract.injectFakesPointer,
        get: _getInjectFakes,
        set: _setInjectFakes,
      );

  static bool _getInjectFakes(ZfaTestingContract root) => root.injectFakes;

  static ZfaTestingContract _setInjectFakes(
    ZfaTestingContract root,
    bool value,
  ) => root.copyWith(injectFakes: value);

  ZorphyLens<ZfaTestingContract, bool> get deterministicClock =>
      const ZorphyLens<ZfaTestingContract, bool>(
        path: ZfaTestingContract.deterministicClockPointer,
        get: _getDeterministicClock,
        set: _setDeterministicClock,
      );

  static bool _getDeterministicClock(ZfaTestingContract root) =>
      root.deterministicClock;

  static ZfaTestingContract _setDeterministicClock(
    ZfaTestingContract root,
    bool value,
  ) => root.copyWith(deterministicClock: value);
}

/// Typed lenses over [ZfaWidgetBridgeDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaWidgetBridgeDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaWidgetBridgeDescriptorLenses {
  const ZfaWidgetBridgeDescriptorLenses();

  ZorphyLens<ZfaWidgetBridgeDescriptor, String> get mountPoint =>
      const ZorphyLens<ZfaWidgetBridgeDescriptor, String>(
        path: ZfaWidgetBridgeDescriptor.mountPointPointer,
        get: _getMountPoint,
        set: _setMountPoint,
      );

  static String _getMountPoint(ZfaWidgetBridgeDescriptor root) =>
      root.mountPoint;

  static ZfaWidgetBridgeDescriptor _setMountPoint(
    ZfaWidgetBridgeDescriptor root,
    String value,
  ) => root.copyWith(mountPoint: value);

  ZorphyLens<ZfaWidgetBridgeDescriptor, bool> get hotReload =>
      const ZorphyLens<ZfaWidgetBridgeDescriptor, bool>(
        path: ZfaWidgetBridgeDescriptor.hotReloadPointer,
        get: _getHotReload,
        set: _setHotReload,
      );

  static bool _getHotReload(ZfaWidgetBridgeDescriptor root) => root.hotReload;

  static ZfaWidgetBridgeDescriptor _setHotReload(
    ZfaWidgetBridgeDescriptor root,
    bool value,
  ) => root.copyWith(hotReload: value);
}

/// Typed lenses over [ZfaLayerSpec] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaLayerSpec.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaLayerSpecLenses {
  const ZfaLayerSpecLenses();

  ZorphyLens<ZfaLayerSpec, List<String>> get publicExports =>
      const ZorphyLens<ZfaLayerSpec, List<String>>(
        path: ZfaLayerSpec.publicExportsPointer,
        get: _getPublicExports,
        set: _setPublicExports,
      );

  static List<String> _getPublicExports(ZfaLayerSpec root) =>
      root.publicExports;

  static ZfaLayerSpec _setPublicExports(
    ZfaLayerSpec root,
    List<String> value,
  ) => root.copyWith(publicExports: value);

  ZorphyLens<ZfaLayerSpec, ZfaPersistenceDescriptor> get persistence =>
      const ZorphyLens<ZfaLayerSpec, ZfaPersistenceDescriptor>(
        path: ZfaLayerSpec.persistencePointer,
        get: _getPersistence,
        set: _setPersistence,
      );

  static ZfaPersistenceDescriptor _getPersistence(ZfaLayerSpec root) =>
      root.persistence;

  static ZfaLayerSpec _setPersistence(
    ZfaLayerSpec root,
    ZfaPersistenceDescriptor value,
  ) => root.copyWith(persistence: value);

  ZorphyLens<ZfaLayerSpec, List<ZfaCapabilityDescriptor>> get capabilities =>
      const ZorphyLens<ZfaLayerSpec, List<ZfaCapabilityDescriptor>>(
        path: ZfaLayerSpec.capabilitiesPointer,
        get: _getCapabilities,
        set: _setCapabilities,
      );

  static List<ZfaCapabilityDescriptor> _getCapabilities(ZfaLayerSpec root) =>
      root.capabilities;

  static ZfaLayerSpec _setCapabilities(
    ZfaLayerSpec root,
    List<ZfaCapabilityDescriptor> value,
  ) => root.copyWith(capabilities: value);

  ZorphyLens<ZfaLayerSpec, ZfaLinkDescriptor> get links =>
      const ZorphyLens<ZfaLayerSpec, ZfaLinkDescriptor>(
        path: ZfaLayerSpec.linksPointer,
        get: _getLinks,
        set: _setLinks,
      );

  static ZfaLinkDescriptor _getLinks(ZfaLayerSpec root) => root.links;

  static ZfaLayerSpec _setLinks(ZfaLayerSpec root, ZfaLinkDescriptor value) =>
      root.copyWith(links: value);

  ZorphyLens<ZfaLayerSpec, ZfaDiBootstrapDescriptor> get diContract =>
      const ZorphyLens<ZfaLayerSpec, ZfaDiBootstrapDescriptor>(
        path: ZfaLayerSpec.diContractPointer,
        get: _getDiContract,
        set: _setDiContract,
      );

  static ZfaDiBootstrapDescriptor _getDiContract(ZfaLayerSpec root) =>
      root.diContract;

  static ZfaLayerSpec _setDiContract(
    ZfaLayerSpec root,
    ZfaDiBootstrapDescriptor value,
  ) => root.copyWith(diContract: value);

  ZorphyLens<ZfaLayerSpec, ZfaTestingContract> get testingContract =>
      const ZorphyLens<ZfaLayerSpec, ZfaTestingContract>(
        path: ZfaLayerSpec.testingContractPointer,
        get: _getTestingContract,
        set: _setTestingContract,
      );

  static ZfaTestingContract _getTestingContract(ZfaLayerSpec root) =>
      root.testingContract;

  static ZfaLayerSpec _setTestingContract(
    ZfaLayerSpec root,
    ZfaTestingContract value,
  ) => root.copyWith(testingContract: value);

  ZorphyLens<ZfaLayerSpec, ZfaWidgetBridgeDescriptor> get flutterBridge =>
      const ZorphyLens<ZfaLayerSpec, ZfaWidgetBridgeDescriptor>(
        path: ZfaLayerSpec.flutterBridgePointer,
        get: _getFlutterBridge,
        set: _setFlutterBridge,
      );

  static ZfaWidgetBridgeDescriptor _getFlutterBridge(ZfaLayerSpec root) =>
      root.flutterBridge;

  static ZfaLayerSpec _setFlutterBridge(
    ZfaLayerSpec root,
    ZfaWidgetBridgeDescriptor value,
  ) => root.copyWith(flutterBridge: value);
}

/// Typed field descriptors over [HiveCePersistenceDescriptor] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `HiveCePersistenceDescriptorFields.all`.
abstract final class HiveCePersistenceDescriptorFields {
  static const ZorphyField<HiveCePersistenceDescriptor, String> boxName =
      ZorphyField<HiveCePersistenceDescriptor, String>(
        name: 'boxName',
        jsonKey: 'boxName',
        pointer: HiveCePersistenceDescriptor.boxNamePointer,
        get: _getBoxName,
        set: _setBoxName,
      );

  static final List<ZorphyField<HiveCePersistenceDescriptor, Object?>> all =
      List.unmodifiable([boxName.asObject]);

  static String _getBoxName(HiveCePersistenceDescriptor root) => root.boxName;

  static HiveCePersistenceDescriptor _setBoxName(
    HiveCePersistenceDescriptor root,
    String value,
  ) => root.copyWith(boxName: value);
}

/// Typed field descriptors over [SqlitePersistenceDescriptor] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `SqlitePersistenceDescriptorFields.all`.
abstract final class SqlitePersistenceDescriptorFields {
  static const ZorphyField<SqlitePersistenceDescriptor, String> tasksTable =
      ZorphyField<SqlitePersistenceDescriptor, String>(
        name: 'tasksTable',
        jsonKey: 'tasksTable',
        pointer: SqlitePersistenceDescriptor.tasksTablePointer,
        get: _getTasksTable,
        set: _setTasksTable,
      );

  static const ZorphyField<SqlitePersistenceDescriptor, String>
  checkpointsTable = ZorphyField<SqlitePersistenceDescriptor, String>(
    name: 'checkpointsTable',
    jsonKey: 'checkpointsTable',
    pointer: SqlitePersistenceDescriptor.checkpointsTablePointer,
    get: _getCheckpointsTable,
    set: _setCheckpointsTable,
  );

  static const ZorphyField<SqlitePersistenceDescriptor, String>
  idempotencyTable = ZorphyField<SqlitePersistenceDescriptor, String>(
    name: 'idempotencyTable',
    jsonKey: 'idempotencyTable',
    pointer: SqlitePersistenceDescriptor.idempotencyTablePointer,
    get: _getIdempotencyTable,
    set: _setIdempotencyTable,
  );

  static const ZorphyField<SqlitePersistenceDescriptor, String> journalTable =
      ZorphyField<SqlitePersistenceDescriptor, String>(
        name: 'journalTable',
        jsonKey: 'journalTable',
        pointer: SqlitePersistenceDescriptor.journalTablePointer,
        get: _getJournalTable,
        set: _setJournalTable,
      );

  static const ZorphyField<SqlitePersistenceDescriptor, String> outboxTable =
      ZorphyField<SqlitePersistenceDescriptor, String>(
        name: 'outboxTable',
        jsonKey: 'outboxTable',
        pointer: SqlitePersistenceDescriptor.outboxTablePointer,
        get: _getOutboxTable,
        set: _setOutboxTable,
      );

  static final List<ZorphyField<SqlitePersistenceDescriptor, Object?>> all =
      List.unmodifiable([
        tasksTable.asObject,
        checkpointsTable.asObject,
        idempotencyTable.asObject,
        journalTable.asObject,
        outboxTable.asObject,
      ]);

  static String _getTasksTable(SqlitePersistenceDescriptor root) =>
      root.tasksTable;

  static SqlitePersistenceDescriptor _setTasksTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(tasksTable: value);

  static String _getCheckpointsTable(SqlitePersistenceDescriptor root) =>
      root.checkpointsTable;

  static SqlitePersistenceDescriptor _setCheckpointsTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(checkpointsTable: value);

  static String _getIdempotencyTable(SqlitePersistenceDescriptor root) =>
      root.idempotencyTable;

  static SqlitePersistenceDescriptor _setIdempotencyTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(idempotencyTable: value);

  static String _getJournalTable(SqlitePersistenceDescriptor root) =>
      root.journalTable;

  static SqlitePersistenceDescriptor _setJournalTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(journalTable: value);

  static String _getOutboxTable(SqlitePersistenceDescriptor root) =>
      root.outboxTable;

  static SqlitePersistenceDescriptor _setOutboxTable(
    SqlitePersistenceDescriptor root,
    String value,
  ) => root.copyWith(outboxTable: value);
}

/// Typed field descriptors over [FileWalPersistenceDescriptor] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `FileWalPersistenceDescriptorFields.all`.
abstract final class FileWalPersistenceDescriptorFields {
  static const ZorphyField<FileWalPersistenceDescriptor, String> directoryPath =
      ZorphyField<FileWalPersistenceDescriptor, String>(
        name: 'directoryPath',
        jsonKey: 'directoryPath',
        pointer: FileWalPersistenceDescriptor.directoryPathPointer,
        get: _getDirectoryPath,
        set: _setDirectoryPath,
      );

  static const ZorphyField<FileWalPersistenceDescriptor, int> schemaVersion =
      ZorphyField<FileWalPersistenceDescriptor, int>(
        name: 'schemaVersion',
        jsonKey: 'schemaVersion',
        pointer: FileWalPersistenceDescriptor.schemaVersionPointer,
        get: _getSchemaVersion,
        set: _setSchemaVersion,
      );

  static final List<ZorphyField<FileWalPersistenceDescriptor, Object?>> all =
      List.unmodifiable([directoryPath.asObject, schemaVersion.asObject]);

  static String _getDirectoryPath(FileWalPersistenceDescriptor root) =>
      root.directoryPath;

  static FileWalPersistenceDescriptor _setDirectoryPath(
    FileWalPersistenceDescriptor root,
    String value,
  ) => root.copyWith(directoryPath: value);

  static int _getSchemaVersion(FileWalPersistenceDescriptor root) =>
      root.schemaVersion;

  static FileWalPersistenceDescriptor _setSchemaVersion(
    FileWalPersistenceDescriptor root,
    int value,
  ) => root.copyWith(schemaVersion: value);
}

/// Typed field descriptors over [ZfaTaskRecoveryOutcome] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaTaskRecoveryOutcomeFields.all`.
abstract final class ZfaTaskRecoveryOutcomeFields {
  static const ZorphyField<ZfaTaskRecoveryOutcome, String> taskId =
      ZorphyField<ZfaTaskRecoveryOutcome, String>(
        name: 'taskId',
        jsonKey: 'taskId',
        pointer: ZfaTaskRecoveryOutcome.taskIdPointer,
        get: _getTaskId,
        set: _setTaskId,
      );

  static const ZorphyField<ZfaTaskRecoveryOutcome, String> taskName =
      ZorphyField<ZfaTaskRecoveryOutcome, String>(
        name: 'taskName',
        jsonKey: 'taskName',
        pointer: ZfaTaskRecoveryOutcome.taskNamePointer,
        get: _getTaskName,
        set: _setTaskName,
      );

  static const ZorphyField<ZfaTaskRecoveryOutcome, int> durationMillis =
      ZorphyField<ZfaTaskRecoveryOutcome, int>(
        name: 'durationMillis',
        jsonKey: 'durationMillis',
        pointer: ZfaTaskRecoveryOutcome.durationMillisPointer,
        get: _getDurationMillis,
        set: _setDurationMillis,
      );

  static const ZorphyField<ZfaTaskRecoveryOutcome, Map<String, Object?>?>
  failureWire = ZorphyField<ZfaTaskRecoveryOutcome, Map<String, Object?>?>(
    name: 'failureWire',
    jsonKey: 'failureWire',
    pointer: ZfaTaskRecoveryOutcome.failureWirePointer,
    get: _getFailureWire,
    set: _setFailureWire,
  );

  static final List<ZorphyField<ZfaTaskRecoveryOutcome, Object?>> all =
      List.unmodifiable([
        taskId.asObject,
        taskName.asObject,
        durationMillis.asObject,
        failureWire.asObject,
      ]);

  static String _getTaskId(ZfaTaskRecoveryOutcome root) => root.taskId;

  static ZfaTaskRecoveryOutcome _setTaskId(
    ZfaTaskRecoveryOutcome root,
    String value,
  ) => root.copyWith(taskId: value);

  static String _getTaskName(ZfaTaskRecoveryOutcome root) => root.taskName;

  static ZfaTaskRecoveryOutcome _setTaskName(
    ZfaTaskRecoveryOutcome root,
    String value,
  ) => root.copyWith(taskName: value);

  static int _getDurationMillis(ZfaTaskRecoveryOutcome root) =>
      root.durationMillis;

  static ZfaTaskRecoveryOutcome _setDurationMillis(
    ZfaTaskRecoveryOutcome root,
    int value,
  ) => root.copyWith(durationMillis: value);

  static Map<String, Object?>? _getFailureWire(ZfaTaskRecoveryOutcome root) =>
      root.failureWire;

  static ZfaTaskRecoveryOutcome _setFailureWire(
    ZfaTaskRecoveryOutcome root,
    Map<String, Object?>? value,
  ) => root.copyWith(failureWire: value);
}

/// Typed field descriptors over [ZfaDiBootstrapDescriptor] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaDiBootstrapDescriptorFields.all`.
abstract final class ZfaDiBootstrapDescriptorFields {
  static const ZorphyField<ZfaDiBootstrapDescriptor, String> entrypoint =
      ZorphyField<ZfaDiBootstrapDescriptor, String>(
        name: 'entrypoint',
        jsonKey: 'entrypoint',
        pointer: ZfaDiBootstrapDescriptor.entrypointPointer,
        get: _getEntrypoint,
        set: _setEntrypoint,
      );

  static const ZorphyField<ZfaDiBootstrapDescriptor, ZfaSingletonPolicy>
  singletonPolicy = ZorphyField<ZfaDiBootstrapDescriptor, ZfaSingletonPolicy>(
    name: 'singletonPolicy',
    jsonKey: 'singletonPolicy',
    pointer: ZfaDiBootstrapDescriptor.singletonPolicyPointer,
    get: _getSingletonPolicy,
    set: _setSingletonPolicy,
  );

  static const ZorphyField<ZfaDiBootstrapDescriptor, ZfaRecoveryPolicy>
  recoveryPolicy = ZorphyField<ZfaDiBootstrapDescriptor, ZfaRecoveryPolicy>(
    name: 'recoveryPolicy',
    jsonKey: 'recoveryPolicy',
    pointer: ZfaDiBootstrapDescriptor.recoveryPolicyPointer,
    get: _getRecoveryPolicy,
    set: _setRecoveryPolicy,
  );

  static final List<ZorphyField<ZfaDiBootstrapDescriptor, Object?>> all =
      List.unmodifiable([
        entrypoint.asObject,
        singletonPolicy.asObject,
        recoveryPolicy.asObject,
      ]);

  static String _getEntrypoint(ZfaDiBootstrapDescriptor root) =>
      root.entrypoint;

  static ZfaDiBootstrapDescriptor _setEntrypoint(
    ZfaDiBootstrapDescriptor root,
    String value,
  ) => root.copyWith(entrypoint: value);

  static ZfaSingletonPolicy _getSingletonPolicy(
    ZfaDiBootstrapDescriptor root,
  ) => root.singletonPolicy;

  static ZfaDiBootstrapDescriptor _setSingletonPolicy(
    ZfaDiBootstrapDescriptor root,
    ZfaSingletonPolicy value,
  ) => root.copyWith(singletonPolicy: value);

  static ZfaRecoveryPolicy _getRecoveryPolicy(ZfaDiBootstrapDescriptor root) =>
      root.recoveryPolicy;

  static ZfaDiBootstrapDescriptor _setRecoveryPolicy(
    ZfaDiBootstrapDescriptor root,
    ZfaRecoveryPolicy value,
  ) => root.copyWith(recoveryPolicy: value);
}

/// Typed field descriptors over [ZfaTestingContract] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaTestingContractFields.all`.
abstract final class ZfaTestingContractFields {
  static const ZorphyField<ZfaTestingContract, bool> injectFakes =
      ZorphyField<ZfaTestingContract, bool>(
        name: 'injectFakes',
        jsonKey: 'injectFakes',
        pointer: ZfaTestingContract.injectFakesPointer,
        get: _getInjectFakes,
        set: _setInjectFakes,
      );

  static const ZorphyField<ZfaTestingContract, bool> deterministicClock =
      ZorphyField<ZfaTestingContract, bool>(
        name: 'deterministicClock',
        jsonKey: 'deterministicClock',
        pointer: ZfaTestingContract.deterministicClockPointer,
        get: _getDeterministicClock,
        set: _setDeterministicClock,
      );

  static final List<ZorphyField<ZfaTestingContract, Object?>> all =
      List.unmodifiable([injectFakes.asObject, deterministicClock.asObject]);

  static bool _getInjectFakes(ZfaTestingContract root) => root.injectFakes;

  static ZfaTestingContract _setInjectFakes(
    ZfaTestingContract root,
    bool value,
  ) => root.copyWith(injectFakes: value);

  static bool _getDeterministicClock(ZfaTestingContract root) =>
      root.deterministicClock;

  static ZfaTestingContract _setDeterministicClock(
    ZfaTestingContract root,
    bool value,
  ) => root.copyWith(deterministicClock: value);
}

/// Typed field descriptors over [ZfaWidgetBridgeDescriptor] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaWidgetBridgeDescriptorFields.all`.
abstract final class ZfaWidgetBridgeDescriptorFields {
  static const ZorphyField<ZfaWidgetBridgeDescriptor, String> mountPoint =
      ZorphyField<ZfaWidgetBridgeDescriptor, String>(
        name: 'mountPoint',
        jsonKey: 'mountPoint',
        pointer: ZfaWidgetBridgeDescriptor.mountPointPointer,
        get: _getMountPoint,
        set: _setMountPoint,
      );

  static const ZorphyField<ZfaWidgetBridgeDescriptor, bool> hotReload =
      ZorphyField<ZfaWidgetBridgeDescriptor, bool>(
        name: 'hotReload',
        jsonKey: 'hotReload',
        pointer: ZfaWidgetBridgeDescriptor.hotReloadPointer,
        get: _getHotReload,
        set: _setHotReload,
      );

  static final List<ZorphyField<ZfaWidgetBridgeDescriptor, Object?>> all =
      List.unmodifiable([mountPoint.asObject, hotReload.asObject]);

  static String _getMountPoint(ZfaWidgetBridgeDescriptor root) =>
      root.mountPoint;

  static ZfaWidgetBridgeDescriptor _setMountPoint(
    ZfaWidgetBridgeDescriptor root,
    String value,
  ) => root.copyWith(mountPoint: value);

  static bool _getHotReload(ZfaWidgetBridgeDescriptor root) => root.hotReload;

  static ZfaWidgetBridgeDescriptor _setHotReload(
    ZfaWidgetBridgeDescriptor root,
    bool value,
  ) => root.copyWith(hotReload: value);
}

/// Typed field descriptors over [ZfaLayerSpec] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaLayerSpecFields.all`.
abstract final class ZfaLayerSpecFields {
  static const ZorphyField<ZfaLayerSpec, List<String>> publicExports =
      ZorphyField<ZfaLayerSpec, List<String>>(
        name: 'publicExports',
        jsonKey: 'publicExports',
        pointer: ZfaLayerSpec.publicExportsPointer,
        get: _getPublicExports,
        set: _setPublicExports,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaPersistenceDescriptor> persistence =
      ZorphyField<ZfaLayerSpec, ZfaPersistenceDescriptor>(
        name: 'persistence',
        jsonKey: 'persistence',
        pointer: ZfaLayerSpec.persistencePointer,
        get: _getPersistence,
        set: _setPersistence,
      );

  static const ZorphyField<ZfaLayerSpec, List<ZfaCapabilityDescriptor>>
  capabilities = ZorphyField<ZfaLayerSpec, List<ZfaCapabilityDescriptor>>(
    name: 'capabilities',
    jsonKey: 'capabilities',
    pointer: ZfaLayerSpec.capabilitiesPointer,
    get: _getCapabilities,
    set: _setCapabilities,
  );

  static const ZorphyField<ZfaLayerSpec, ZfaLinkDescriptor> links =
      ZorphyField<ZfaLayerSpec, ZfaLinkDescriptor>(
        name: 'links',
        jsonKey: 'links',
        pointer: ZfaLayerSpec.linksPointer,
        get: _getLinks,
        set: _setLinks,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaDiBootstrapDescriptor> diContract =
      ZorphyField<ZfaLayerSpec, ZfaDiBootstrapDescriptor>(
        name: 'diContract',
        jsonKey: 'diContract',
        pointer: ZfaLayerSpec.diContractPointer,
        get: _getDiContract,
        set: _setDiContract,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaTestingContract> testingContract =
      ZorphyField<ZfaLayerSpec, ZfaTestingContract>(
        name: 'testingContract',
        jsonKey: 'testingContract',
        pointer: ZfaLayerSpec.testingContractPointer,
        get: _getTestingContract,
        set: _setTestingContract,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaWidgetBridgeDescriptor>
  flutterBridge = ZorphyField<ZfaLayerSpec, ZfaWidgetBridgeDescriptor>(
    name: 'flutterBridge',
    jsonKey: 'flutterBridge',
    pointer: ZfaLayerSpec.flutterBridgePointer,
    get: _getFlutterBridge,
    set: _setFlutterBridge,
  );

  static final List<ZorphyField<ZfaLayerSpec, Object?>> all = List.unmodifiable(
    [
      publicExports.asObject,
      persistence.asObject,
      capabilities.asObject,
      links.asObject,
      diContract.asObject,
      testingContract.asObject,
      flutterBridge.asObject,
    ],
  );

  static List<String> _getPublicExports(ZfaLayerSpec root) =>
      root.publicExports;

  static ZfaLayerSpec _setPublicExports(
    ZfaLayerSpec root,
    List<String> value,
  ) => root.copyWith(publicExports: value);

  static ZfaPersistenceDescriptor _getPersistence(ZfaLayerSpec root) =>
      root.persistence;

  static ZfaLayerSpec _setPersistence(
    ZfaLayerSpec root,
    ZfaPersistenceDescriptor value,
  ) => root.copyWith(persistence: value);

  static List<ZfaCapabilityDescriptor> _getCapabilities(ZfaLayerSpec root) =>
      root.capabilities;

  static ZfaLayerSpec _setCapabilities(
    ZfaLayerSpec root,
    List<ZfaCapabilityDescriptor> value,
  ) => root.copyWith(capabilities: value);

  static ZfaLinkDescriptor _getLinks(ZfaLayerSpec root) => root.links;

  static ZfaLayerSpec _setLinks(ZfaLayerSpec root, ZfaLinkDescriptor value) =>
      root.copyWith(links: value);

  static ZfaDiBootstrapDescriptor _getDiContract(ZfaLayerSpec root) =>
      root.diContract;

  static ZfaLayerSpec _setDiContract(
    ZfaLayerSpec root,
    ZfaDiBootstrapDescriptor value,
  ) => root.copyWith(diContract: value);

  static ZfaTestingContract _getTestingContract(ZfaLayerSpec root) =>
      root.testingContract;

  static ZfaLayerSpec _setTestingContract(
    ZfaLayerSpec root,
    ZfaTestingContract value,
  ) => root.copyWith(testingContract: value);

  static ZfaWidgetBridgeDescriptor _getFlutterBridge(ZfaLayerSpec root) =>
      root.flutterBridge;

  static ZfaLayerSpec _setFlutterBridge(
    ZfaLayerSpec root,
    ZfaWidgetBridgeDescriptor value,
  ) => root.copyWith(flutterBridge: value);
}

/// The reflection-free value descriptor for [SqlitePersistenceDescriptor] (arrrrny/zorphy#1167).
final class _SqlitePersistenceDescriptorDescriptor
    implements ZorphyValueDescriptor<SqlitePersistenceDescriptor> {
  const _SqlitePersistenceDescriptorDescriptor._();

  String get typeName {
    return 'SqlitePersistenceDescriptor';
  }

  List<Field<SqlitePersistenceDescriptor, Object?>> get fields {
    return [
      Field<SqlitePersistenceDescriptor, Object?>(
        'tasksTable',
        (entity) => entity.tasksTable,
        (entity, value) => entity.copyWith(tasksTable: value as String),
      ),
      Field<SqlitePersistenceDescriptor, Object?>(
        'checkpointsTable',
        (entity) => entity.checkpointsTable,
        (entity, value) => entity.copyWith(checkpointsTable: value as String),
      ),
      Field<SqlitePersistenceDescriptor, Object?>(
        'idempotencyTable',
        (entity) => entity.idempotencyTable,
        (entity, value) => entity.copyWith(idempotencyTable: value as String),
      ),
      Field<SqlitePersistenceDescriptor, Object?>(
        'journalTable',
        (entity) => entity.journalTable,
        (entity, value) => entity.copyWith(journalTable: value as String),
      ),
      Field<SqlitePersistenceDescriptor, Object?>(
        'outboxTable',
        (entity) => entity.outboxTable,
        (entity, value) => entity.copyWith(outboxTable: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(SqlitePersistenceDescriptor entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<SqlitePersistenceDescriptor> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return SqlitePersistenceDescriptor.fromWire(raw, mode: mode);
  }

  Field<SqlitePersistenceDescriptor, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

/// The reflection-free value descriptor for [FileWalPersistenceDescriptor] (arrrrny/zorphy#1167).
final class _FileWalPersistenceDescriptorDescriptor
    implements ZorphyValueDescriptor<FileWalPersistenceDescriptor> {
  const _FileWalPersistenceDescriptorDescriptor._();

  String get typeName {
    return 'FileWalPersistenceDescriptor';
  }

  List<Field<FileWalPersistenceDescriptor, Object?>> get fields {
    return [
      Field<FileWalPersistenceDescriptor, Object?>(
        'directoryPath',
        (entity) => entity.directoryPath,
        (entity, value) => entity.copyWith(directoryPath: value as String),
      ),
      Field<FileWalPersistenceDescriptor, Object?>(
        'schemaVersion',
        (entity) => entity.schemaVersion,
        (entity, value) => entity.copyWith(schemaVersion: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(FileWalPersistenceDescriptor entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<FileWalPersistenceDescriptor> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return FileWalPersistenceDescriptor.fromWire(raw, mode: mode);
  }

  Field<FileWalPersistenceDescriptor, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

/// The reflection-free value descriptor for [ZfaTaskRecoveryOutcome] (arrrrny/zorphy#1167).
final class _ZfaTaskRecoveryOutcomeDescriptor
    implements ZorphyValueDescriptor<ZfaTaskRecoveryOutcome> {
  const _ZfaTaskRecoveryOutcomeDescriptor._();

  String get typeName {
    return 'ZfaTaskRecoveryOutcome';
  }

  List<Field<ZfaTaskRecoveryOutcome, Object?>> get fields {
    return [
      Field<ZfaTaskRecoveryOutcome, Object?>(
        'taskId',
        (entity) => entity.taskId,
        (entity, value) => entity.copyWith(taskId: value as String),
      ),
      Field<ZfaTaskRecoveryOutcome, Object?>(
        'taskName',
        (entity) => entity.taskName,
        (entity, value) => entity.copyWith(taskName: value as String),
      ),
      Field<ZfaTaskRecoveryOutcome, Object?>(
        'durationMillis',
        (entity) => entity.durationMillis,
        (entity, value) => entity.copyWith(durationMillis: value as int),
      ),
      Field<ZfaTaskRecoveryOutcome, Object?>(
        'failureWire',
        (entity) => entity.failureWire,
        (entity, value) =>
            entity.copyWith(failureWire: value as Map<String, Object?>?),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaTaskRecoveryOutcome entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaTaskRecoveryOutcome> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaTaskRecoveryOutcome.fromWire(raw, mode: mode);
  }

  Field<ZfaTaskRecoveryOutcome, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

/// The reflection-free value descriptor for [ZfaDiBootstrapDescriptor] (arrrrny/zorphy#1167).
final class _ZfaDiBootstrapDescriptorDescriptor
    implements ZorphyValueDescriptor<ZfaDiBootstrapDescriptor> {
  const _ZfaDiBootstrapDescriptorDescriptor._();

  String get typeName {
    return 'ZfaDiBootstrapDescriptor';
  }

  List<Field<ZfaDiBootstrapDescriptor, Object?>> get fields {
    return [
      Field<ZfaDiBootstrapDescriptor, Object?>(
        'entrypoint',
        (entity) => entity.entrypoint,
        (entity, value) => entity.copyWith(entrypoint: value as String),
      ),
      Field<ZfaDiBootstrapDescriptor, Object?>(
        'singletonPolicy',
        (entity) => entity.singletonPolicy,
        (entity, value) =>
            entity.copyWith(singletonPolicy: value as ZfaSingletonPolicy),
      ),
      Field<ZfaDiBootstrapDescriptor, Object?>(
        'recoveryPolicy',
        (entity) => entity.recoveryPolicy,
        (entity, value) =>
            entity.copyWith(recoveryPolicy: value as ZfaRecoveryPolicy),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaDiBootstrapDescriptor entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaDiBootstrapDescriptor> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaDiBootstrapDescriptor.fromWire(raw, mode: mode);
  }

  Field<ZfaDiBootstrapDescriptor, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

/// The reflection-free value descriptor for [ZfaTestingContract] (arrrrny/zorphy#1167).
final class _ZfaTestingContractDescriptor
    implements ZorphyValueDescriptor<ZfaTestingContract> {
  const _ZfaTestingContractDescriptor._();

  String get typeName {
    return 'ZfaTestingContract';
  }

  List<Field<ZfaTestingContract, Object?>> get fields {
    return [
      Field<ZfaTestingContract, Object?>(
        'injectFakes',
        (entity) => entity.injectFakes,
        (entity, value) => entity.copyWith(injectFakes: value as bool),
      ),
      Field<ZfaTestingContract, Object?>(
        'deterministicClock',
        (entity) => entity.deterministicClock,
        (entity, value) => entity.copyWith(deterministicClock: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaTestingContract entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaTestingContract> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaTestingContract.fromWire(raw, mode: mode);
  }

  Field<ZfaTestingContract, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

/// The reflection-free value descriptor for [ZfaWidgetBridgeDescriptor] (arrrrny/zorphy#1167).
final class _ZfaWidgetBridgeDescriptorDescriptor
    implements ZorphyValueDescriptor<ZfaWidgetBridgeDescriptor> {
  const _ZfaWidgetBridgeDescriptorDescriptor._();

  String get typeName {
    return 'ZfaWidgetBridgeDescriptor';
  }

  List<Field<ZfaWidgetBridgeDescriptor, Object?>> get fields {
    return [
      Field<ZfaWidgetBridgeDescriptor, Object?>(
        'mountPoint',
        (entity) => entity.mountPoint,
        (entity, value) => entity.copyWith(mountPoint: value as String),
      ),
      Field<ZfaWidgetBridgeDescriptor, Object?>(
        'hotReload',
        (entity) => entity.hotReload,
        (entity, value) => entity.copyWith(hotReload: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaWidgetBridgeDescriptor entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaWidgetBridgeDescriptor> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaWidgetBridgeDescriptor.fromWire(raw, mode: mode);
  }

  Field<ZfaWidgetBridgeDescriptor, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

/// The reflection-free value descriptor for [ZfaLayerSpec] (arrrrny/zorphy#1167).
final class _ZfaLayerSpecDescriptor
    implements ZorphyValueDescriptor<ZfaLayerSpec> {
  const _ZfaLayerSpecDescriptor._();

  String get typeName {
    return 'ZfaLayerSpec';
  }

  List<Field<ZfaLayerSpec, Object?>> get fields {
    return [
      Field<ZfaLayerSpec, Object?>(
        'publicExports',
        (entity) => entity.publicExports,
        (entity, value) =>
            entity.copyWith(publicExports: value as List<String>),
      ),
      Field<ZfaLayerSpec, Object?>(
        'persistence',
        (entity) => entity.persistence,
        (entity, value) =>
            entity.copyWith(persistence: value as ZfaPersistenceDescriptor),
      ),
      Field<ZfaLayerSpec, Object?>(
        'capabilities',
        (entity) => entity.capabilities,
        (entity, value) => entity.copyWith(
          capabilities: value as List<ZfaCapabilityDescriptor>,
        ),
      ),
      Field<ZfaLayerSpec, Object?>(
        'links',
        (entity) => entity.links,
        (entity, value) => entity.copyWith(links: value as ZfaLinkDescriptor),
      ),
      Field<ZfaLayerSpec, Object?>(
        'diContract',
        (entity) => entity.diContract,
        (entity, value) =>
            entity.copyWith(diContract: value as ZfaDiBootstrapDescriptor),
      ),
      Field<ZfaLayerSpec, Object?>(
        'testingContract',
        (entity) => entity.testingContract,
        (entity, value) =>
            entity.copyWith(testingContract: value as ZfaTestingContract),
      ),
      Field<ZfaLayerSpec, Object?>(
        'flutterBridge',
        (entity) => entity.flutterBridge,
        (entity, value) =>
            entity.copyWith(flutterBridge: value as ZfaWidgetBridgeDescriptor),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaLayerSpec entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaLayerSpec> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaLayerSpec.fromWire(raw, mode: mode);
  }

  Field<ZfaLayerSpec, Object?>? fieldByPath(String jsonPointer) {
    final name = jsonPointer.startsWith('/')
        ? jsonPointer.substring(1)
        : jsonPointer;
    for (final field in fields) {
      if (field.name == name) return field;
    }
    return null;
  }
}

extension ZfaPersistenceDescriptorWhenE on ZfaPersistenceDescriptor {
  T when<T>({
    required T Function(InMemoryPersistenceDescriptor)
    inMemoryPersistenceDescriptor,
    required T Function(HiveCePersistenceDescriptor)
    hiveCePersistenceDescriptor,
    required T Function(SqlitePersistenceDescriptor)
    sqlitePersistenceDescriptor,
    required T Function(FileWalPersistenceDescriptor)
    fileWalPersistenceDescriptor,
  }) {
    return switch (this) {
      InMemoryPersistenceDescriptor value => inMemoryPersistenceDescriptor(
        value,
      ),
      HiveCePersistenceDescriptor value => hiveCePersistenceDescriptor(value),
      SqlitePersistenceDescriptor value => sqlitePersistenceDescriptor(value),
      FileWalPersistenceDescriptor value => fileWalPersistenceDescriptor(value),
    };
  }

  T maybeWhen<T>({
    T Function(InMemoryPersistenceDescriptor)? inMemoryPersistenceDescriptor,
    T Function(HiveCePersistenceDescriptor)? hiveCePersistenceDescriptor,
    T Function(SqlitePersistenceDescriptor)? sqlitePersistenceDescriptor,
    T Function(FileWalPersistenceDescriptor)? fileWalPersistenceDescriptor,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is InMemoryPersistenceDescriptor) {
      final callback = inMemoryPersistenceDescriptor;
      return callback == null ? orElse() : callback(self);
    }
    if (self is HiveCePersistenceDescriptor) {
      final callback = hiveCePersistenceDescriptor;
      return callback == null ? orElse() : callback(self);
    }
    if (self is SqlitePersistenceDescriptor) {
      final callback = sqlitePersistenceDescriptor;
      return callback == null ? orElse() : callback(self);
    }
    if (self is FileWalPersistenceDescriptor) {
      final callback = fileWalPersistenceDescriptor;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension ZfaSingletonPolicyWhenE on ZfaSingletonPolicy {
  T when<T>({
    required T Function(EagerSingletonPolicy) eagerSingletonPolicy,
    required T Function(LazySingletonPolicy) lazySingletonPolicy,
  }) {
    return switch (this) {
      EagerSingletonPolicy value => eagerSingletonPolicy(value),
      LazySingletonPolicy value => lazySingletonPolicy(value),
    };
  }

  T maybeWhen<T>({
    T Function(EagerSingletonPolicy)? eagerSingletonPolicy,
    T Function(LazySingletonPolicy)? lazySingletonPolicy,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is EagerSingletonPolicy) {
      final callback = eagerSingletonPolicy;
      return callback == null ? orElse() : callback(self);
    }
    if (self is LazySingletonPolicy) {
      final callback = lazySingletonPolicy;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension ZfaRecoveryPolicyWhenE on ZfaRecoveryPolicy {
  T when<T>({
    required T Function(RecoverOnStartupPolicy) recoverOnStartupPolicy,
    required T Function(DeferRecoveryPolicy) deferRecoveryPolicy,
  }) {
    return switch (this) {
      RecoverOnStartupPolicy value => recoverOnStartupPolicy(value),
      DeferRecoveryPolicy value => deferRecoveryPolicy(value),
    };
  }

  T maybeWhen<T>({
    T Function(RecoverOnStartupPolicy)? recoverOnStartupPolicy,
    T Function(DeferRecoveryPolicy)? deferRecoveryPolicy,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is RecoverOnStartupPolicy) {
      final callback = recoverOnStartupPolicy;
      return callback == null ? orElse() : callback(self);
    }
    if (self is DeferRecoveryPolicy) {
      final callback = deferRecoveryPolicy;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension InMemoryPersistenceDescriptorMorphing
    on InMemoryPersistenceDescriptor {
  HiveCePersistenceDescriptor changeToHiveCePersistenceDescriptor({
    required String boxName,
  }) {
    return HiveCePersistenceDescriptor.fromTrusted(boxName: boxName);
  }

  SqlitePersistenceDescriptor changeToSqlitePersistenceDescriptor({
    required String tasksTable,
    required String checkpointsTable,
    required String idempotencyTable,
    required String journalTable,
    required String outboxTable,
  }) {
    return SqlitePersistenceDescriptor.fromTrusted(
      tasksTable: tasksTable,
      checkpointsTable: checkpointsTable,
      idempotencyTable: idempotencyTable,
      journalTable: journalTable,
      outboxTable: outboxTable,
    );
  }

  FileWalPersistenceDescriptor changeToFileWalPersistenceDescriptor({
    required String directoryPath,
    required int schemaVersion,
  }) {
    return FileWalPersistenceDescriptor.fromTrusted(
      directoryPath: directoryPath,
      schemaVersion: schemaVersion,
    );
  }
}

extension HiveCePersistenceDescriptorMorphing on HiveCePersistenceDescriptor {
  InMemoryPersistenceDescriptor changeToInMemoryPersistenceDescriptor() {
    return InMemoryPersistenceDescriptor.fromTrusted();
  }

  SqlitePersistenceDescriptor changeToSqlitePersistenceDescriptor({
    required String tasksTable,
    required String checkpointsTable,
    required String idempotencyTable,
    required String journalTable,
    required String outboxTable,
  }) {
    return SqlitePersistenceDescriptor.fromTrusted(
      tasksTable: tasksTable,
      checkpointsTable: checkpointsTable,
      idempotencyTable: idempotencyTable,
      journalTable: journalTable,
      outboxTable: outboxTable,
    );
  }

  FileWalPersistenceDescriptor changeToFileWalPersistenceDescriptor({
    required String directoryPath,
    required int schemaVersion,
  }) {
    return FileWalPersistenceDescriptor.fromTrusted(
      directoryPath: directoryPath,
      schemaVersion: schemaVersion,
    );
  }
}

extension SqlitePersistenceDescriptorMorphing on SqlitePersistenceDescriptor {
  InMemoryPersistenceDescriptor changeToInMemoryPersistenceDescriptor() {
    return InMemoryPersistenceDescriptor.fromTrusted();
  }

  HiveCePersistenceDescriptor changeToHiveCePersistenceDescriptor({
    required String boxName,
  }) {
    return HiveCePersistenceDescriptor.fromTrusted(boxName: boxName);
  }

  FileWalPersistenceDescriptor changeToFileWalPersistenceDescriptor({
    required String directoryPath,
    required int schemaVersion,
  }) {
    return FileWalPersistenceDescriptor.fromTrusted(
      directoryPath: directoryPath,
      schemaVersion: schemaVersion,
    );
  }
}

extension FileWalPersistenceDescriptorMorphing on FileWalPersistenceDescriptor {
  InMemoryPersistenceDescriptor changeToInMemoryPersistenceDescriptor() {
    return InMemoryPersistenceDescriptor.fromTrusted();
  }

  HiveCePersistenceDescriptor changeToHiveCePersistenceDescriptor({
    required String boxName,
  }) {
    return HiveCePersistenceDescriptor.fromTrusted(boxName: boxName);
  }

  SqlitePersistenceDescriptor changeToSqlitePersistenceDescriptor({
    required String tasksTable,
    required String checkpointsTable,
    required String idempotencyTable,
    required String journalTable,
    required String outboxTable,
  }) {
    return SqlitePersistenceDescriptor.fromTrusted(
      tasksTable: tasksTable,
      checkpointsTable: checkpointsTable,
      idempotencyTable: idempotencyTable,
      journalTable: journalTable,
      outboxTable: outboxTable,
    );
  }
}

extension EagerSingletonPolicyMorphing on EagerSingletonPolicy {
  LazySingletonPolicy changeToLazySingletonPolicy() {
    return LazySingletonPolicy.fromTrusted();
  }
}

extension LazySingletonPolicyMorphing on LazySingletonPolicy {
  EagerSingletonPolicy changeToEagerSingletonPolicy() {
    return EagerSingletonPolicy.fromTrusted();
  }
}

extension RecoverOnStartupPolicyMorphing on RecoverOnStartupPolicy {
  DeferRecoveryPolicy changeToDeferRecoveryPolicy() {
    return DeferRecoveryPolicy.fromTrusted();
  }
}

extension DeferRecoveryPolicyMorphing on DeferRecoveryPolicy {
  RecoverOnStartupPolicy changeToRecoverOnStartupPolicy() {
    return RecoverOnStartupPolicy.fromTrusted();
  }
}
