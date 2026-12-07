// dart format width=80
part of 'zfa_layer_spec.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
sealed class ZfaPersistenceDescriptor implements ZorphyUnionBase {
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
      '/boxName' => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: '/boxName',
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
      '/tasksTable' => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: '/tasksTable',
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
      '/checkpointsTable' => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: '/checkpointsTable',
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
      '/idempotencyTable' => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: '/idempotencyTable',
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
      '/journalTable' => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: '/journalTable',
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
      '/outboxTable' => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: '/outboxTable',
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
      '/directoryPath' => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: '/directoryPath',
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
      '/schemaVersion' => ZorphyLens<ZfaPersistenceDescriptor, Object?>(
        path: '/schemaVersion',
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
    implements ZorphyUnionBase {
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
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding InMemoryPersistenceDescriptor',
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
    implements ZorphyUnionBase {
  const HiveCePersistenceDescriptor.fromTrusted({required this.boxName});

  final String boxName;

  static const HiveCePersistenceDescriptorLenses lenses =
      HiveCePersistenceDescriptorLenses();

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
      '/boxName',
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
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding HiveCePersistenceDescriptor',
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
      '/boxName' => ZorphyLens<HiveCePersistenceDescriptor, Object?>(
        path: '/boxName',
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
    implements ZorphyValueBase {
  const SqlitePersistenceDescriptor.fromTrusted({
    required this.tasksTable,
    required this.checkpointsTable,
    required this.idempotencyTable,
    required this.journalTable,
    required this.outboxTable,
  });

  final String tasksTable;

  final String checkpointsTable;

  final String idempotencyTable;

  final String journalTable;

  final String outboxTable;

  static const SqlitePersistenceDescriptorLenses lenses =
      SqlitePersistenceDescriptorLenses();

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
    final String? _tasksTable = _boundaryAs<String>(
      raw_tasksTable,
      '/tasksTable',
      violations,
    );
    final Object? raw_checkpointsTable = rawMap['checkpointsTable'];
    final String? _checkpointsTable = _boundaryAs<String>(
      raw_checkpointsTable,
      '/checkpointsTable',
      violations,
    );
    final Object? raw_idempotencyTable = rawMap['idempotencyTable'];
    final String? _idempotencyTable = _boundaryAs<String>(
      raw_idempotencyTable,
      '/idempotencyTable',
      violations,
    );
    final Object? raw_journalTable = rawMap['journalTable'];
    final String? _journalTable = _boundaryAs<String>(
      raw_journalTable,
      '/journalTable',
      violations,
    );
    final Object? raw_outboxTable = rawMap['outboxTable'];
    final String? _outboxTable = _boundaryAs<String>(
      raw_outboxTable,
      '/outboxTable',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<SqlitePersistenceDescriptor>(
        targetType: 'SqlitePersistenceDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<SqlitePersistenceDescriptor>(
      SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: _tasksTable!,
        checkpointsTable: _checkpointsTable!,
        idempotencyTable: _idempotencyTable!,
        journalTable: _journalTable!,
        outboxTable: _outboxTable!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding SqlitePersistenceDescriptor',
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
      '/tasksTable' => ZorphyLens<SqlitePersistenceDescriptor, Object?>(
        path: '/tasksTable',
        get: (root) => root.tasksTable,
        set: (root, value) => root.copyWith(tasksTable: value as String),
      ),
      '/checkpointsTable' => ZorphyLens<SqlitePersistenceDescriptor, Object?>(
        path: '/checkpointsTable',
        get: (root) => root.checkpointsTable,
        set: (root, value) => root.copyWith(checkpointsTable: value as String),
      ),
      '/idempotencyTable' => ZorphyLens<SqlitePersistenceDescriptor, Object?>(
        path: '/idempotencyTable',
        get: (root) => root.idempotencyTable,
        set: (root, value) => root.copyWith(idempotencyTable: value as String),
      ),
      '/journalTable' => ZorphyLens<SqlitePersistenceDescriptor, Object?>(
        path: '/journalTable',
        get: (root) => root.journalTable,
        set: (root, value) => root.copyWith(journalTable: value as String),
      ),
      '/outboxTable' => ZorphyLens<SqlitePersistenceDescriptor, Object?>(
        path: '/outboxTable',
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
    implements ZorphyValueBase {
  const FileWalPersistenceDescriptor.fromTrusted({
    required this.directoryPath,
    required this.schemaVersion,
  });

  final String directoryPath;

  final int schemaVersion;

  static const FileWalPersistenceDescriptorLenses lenses =
      FileWalPersistenceDescriptorLenses();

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
      '/directoryPath',
      violations,
    );
    final Object? raw_schemaVersion = rawMap['schemaVersion'];
    final int? _schemaVersion = _boundaryAs<int>(
      raw_schemaVersion,
      '/schemaVersion',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<FileWalPersistenceDescriptor>(
        targetType: 'FileWalPersistenceDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<FileWalPersistenceDescriptor>(
      FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: _directoryPath!,
        schemaVersion: _schemaVersion!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding FileWalPersistenceDescriptor',
      );
    }
    final map = <String, Object?>{'kind': 'file_wal_persistence_descriptor'};
    map['directoryPath'] = this.directoryPath;
    map['schemaVersion'] = this.schemaVersion;
    return map;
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
      '/directoryPath' => ZorphyLens<FileWalPersistenceDescriptor, Object?>(
        path: '/directoryPath',
        get: (root) => root.directoryPath,
        set: (root, value) => root.copyWith(directoryPath: value as String),
      ),
      '/schemaVersion' => ZorphyLens<FileWalPersistenceDescriptor, Object?>(
        path: '/schemaVersion',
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

  static ZfaPersistenceDescriptor single({int seed = 0}) {
    return switch (seed % 4) {
      0 => InMemoryPersistenceDescriptorMockData.single(seed: seed),
      1 => HiveCePersistenceDescriptorMockData.single(seed: seed),
      2 => SqlitePersistenceDescriptorMockData.single(seed: seed),
      3 => FileWalPersistenceDescriptorMockData.single(seed: seed),
      _ => throw StateError('seed outside the rotation'),
    };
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

  static InMemoryPersistenceDescriptor single({int seed = 0}) {
    return const InMemoryPersistenceDescriptor();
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

  static HiveCePersistenceDescriptor single({int seed = 0}) {
    return HiveCePersistenceDescriptor.fromTrusted(boxName: 'boxname-${seed}');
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

  static SqlitePersistenceDescriptor single({int seed = 0}) {
    return SqlitePersistenceDescriptor.fromTrusted(
      tasksTable: 'taskstable-${seed}',
      checkpointsTable: 'checkpointstable-${seed}',
      idempotencyTable: 'idempotencytable-${seed}',
      journalTable: 'journaltable-${seed}',
      outboxTable: 'outboxtable-${seed}',
    );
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

  static FileWalPersistenceDescriptor single({int seed = 0}) {
    return FileWalPersistenceDescriptor.fromTrusted(
      directoryPath: 'directorypath-${seed}',
      schemaVersion: seed % 97 + 327,
    );
  }

  static List<FileWalPersistenceDescriptor> list({int count = 10}) {
    return List<FileWalPersistenceDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaDiBootstrapDescriptor implements ZorphyValueBase {
  const ZfaDiBootstrapDescriptor.fromTrusted({
    required this.entrypoint,
    required this.eagerSingletons,
  });

  final String entrypoint;

  final bool eagerSingletons;

  static const ZfaDiBootstrapDescriptorLenses lenses =
      ZfaDiBootstrapDescriptorLenses();

  ZfaDiBootstrapDescriptorCopyWith get copyWith =>
      _ZfaDiBootstrapDescriptorCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaDiBootstrapDescriptor &&
        this.entrypoint == other.entrypoint &&
        this.eagerSingletons == other.eagerSingletons;
  }

  @override
  int get hashCode => Object.hashAll([entrypoint, eagerSingletons]);

  @override
  String toString() =>
      'ZfaDiBootstrapDescriptor(entrypoint: ${entrypoint}, eagerSingletons: ${eagerSingletons})';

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
        if (!<String>{'entrypoint', 'eagerSingletons'}.contains(key)) {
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
      '/entrypoint',
      violations,
    );
    final Object? raw_eagerSingletons = rawMap['eagerSingletons'];
    final bool? _eagerSingletons = _boundaryAs<bool>(
      raw_eagerSingletons,
      '/eagerSingletons',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaDiBootstrapDescriptor>(
        targetType: 'ZfaDiBootstrapDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaDiBootstrapDescriptor>(
      ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: _entrypoint!,
        eagerSingletons: _eagerSingletons!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaDiBootstrapDescriptor',
      );
    }
    final map = <String, Object?>{};
    map['entrypoint'] = this.entrypoint;
    map['eagerSingletons'] = this.eagerSingletons;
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
    return switch (pointer) {
      '/entrypoint' => ZorphyLens<ZfaDiBootstrapDescriptor, Object?>(
        path: '/entrypoint',
        get: (root) => root.entrypoint,
        set: (root, value) => root.copyWith(entrypoint: value as String),
      ),
      '/eagerSingletons' => ZorphyLens<ZfaDiBootstrapDescriptor, Object?>(
        path: '/eagerSingletons',
        get: (root) => root.eagerSingletons,
        set: (root, value) => root.copyWith(eagerSingletons: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaDiBootstrapDescriptorCopyWith {
  ZfaDiBootstrapDescriptor call({String? entrypoint, bool? eagerSingletons});
}

final class _ZfaDiBootstrapDescriptorCopyWith
    implements ZfaDiBootstrapDescriptorCopyWith {
  const _ZfaDiBootstrapDescriptorCopyWith(this._value);

  final ZfaDiBootstrapDescriptor _value;

  @override
  ZfaDiBootstrapDescriptor call({Object? entrypoint, Object? eagerSingletons}) {
    _value;
    return ZfaDiBootstrapDescriptor.fromTrusted(
      entrypoint: entrypoint == null ? _value.entrypoint : entrypoint as String,
      eagerSingletons: eagerSingletons == null
          ? _value.eagerSingletons
          : eagerSingletons as bool,
    );
  }
}

class ZfaDiBootstrapDescriptorMockData {
  ZfaDiBootstrapDescriptorMockData._();

  static ZfaDiBootstrapDescriptor single({int seed = 0}) {
    return ZfaDiBootstrapDescriptor.fromTrusted(
      entrypoint: 'entrypoint-${seed}',
      eagerSingletons: seed.isEven,
    );
  }

  static List<ZfaDiBootstrapDescriptor> list({int count = 10}) {
    return List<ZfaDiBootstrapDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaTestingContract implements ZorphyValueBase {
  const ZfaTestingContract.fromTrusted({
    required this.injectFakes,
    required this.deterministicClock,
  });

  final bool injectFakes;

  final bool deterministicClock;

  static const ZfaTestingContractLenses lenses = ZfaTestingContractLenses();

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
    final bool? _injectFakes = _boundaryAs<bool>(
      raw_injectFakes,
      '/injectFakes',
      violations,
    );
    final Object? raw_deterministicClock = rawMap['deterministicClock'];
    final bool? _deterministicClock = _boundaryAs<bool>(
      raw_deterministicClock,
      '/deterministicClock',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaTestingContract>(
        targetType: 'ZfaTestingContract',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaTestingContract>(
      ZfaTestingContract.fromTrusted(
        injectFakes: _injectFakes!,
        deterministicClock: _deterministicClock!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaTestingContract',
      );
    }
    final map = <String, Object?>{};
    map['injectFakes'] = this.injectFakes;
    map['deterministicClock'] = this.deterministicClock;
    return map;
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
      '/injectFakes' => ZorphyLens<ZfaTestingContract, Object?>(
        path: '/injectFakes',
        get: (root) => root.injectFakes,
        set: (root, value) => root.copyWith(injectFakes: value as bool),
      ),
      '/deterministicClock' => ZorphyLens<ZfaTestingContract, Object?>(
        path: '/deterministicClock',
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

  static ZfaTestingContract single({int seed = 0}) {
    return ZfaTestingContract.fromTrusted(
      injectFakes: (seed + 77) % 2 == 0,
      deterministicClock: seed.isEven,
    );
  }

  static List<ZfaTestingContract> list({int count = 10}) {
    return List<ZfaTestingContract>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaWidgetBridgeDescriptor implements ZorphyValueBase {
  const ZfaWidgetBridgeDescriptor.fromTrusted({
    required this.mountPoint,
    required this.hotReload,
  });

  final String mountPoint;

  final bool hotReload;

  static const ZfaWidgetBridgeDescriptorLenses lenses =
      ZfaWidgetBridgeDescriptorLenses();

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
      '/mountPoint',
      violations,
    );
    final Object? raw_hotReload = rawMap['hotReload'];
    final bool? _hotReload = _boundaryAs<bool>(
      raw_hotReload,
      '/hotReload',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaWidgetBridgeDescriptor>(
        targetType: 'ZfaWidgetBridgeDescriptor',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaWidgetBridgeDescriptor>(
      ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: _mountPoint!,
        hotReload: _hotReload!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaWidgetBridgeDescriptor',
      );
    }
    final map = <String, Object?>{};
    map['mountPoint'] = this.mountPoint;
    map['hotReload'] = this.hotReload;
    return map;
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
      '/mountPoint' => ZorphyLens<ZfaWidgetBridgeDescriptor, Object?>(
        path: '/mountPoint',
        get: (root) => root.mountPoint,
        set: (root, value) => root.copyWith(mountPoint: value as String),
      ),
      '/hotReload' => ZorphyLens<ZfaWidgetBridgeDescriptor, Object?>(
        path: '/hotReload',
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

  static ZfaWidgetBridgeDescriptor single({int seed = 0}) {
    return ZfaWidgetBridgeDescriptor.fromTrusted(
      mountPoint: 'mountpoint-${seed}',
      hotReload: seed.isEven,
    );
  }

  static List<ZfaWidgetBridgeDescriptor> list({int count = 10}) {
    return List<ZfaWidgetBridgeDescriptor>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

final class ZfaLayerSpec implements ZorphyValueBase {
  ZfaLayerSpec.fromTrusted({
    required List<String> publicExports,
    required this.persistence,
    required this.capabilities,
    required this.links,
    required this.diContract,
    required this.testingContract,
    required this.flutterBridge,
  }) : publicExports = List<String>.of(publicExports);

  final List<String> publicExports;

  final ZfaPersistenceDescriptor persistence;

  final ZfaCapabilityDescriptor capabilities;

  final ZfaLinkDescriptor links;

  final ZfaDiBootstrapDescriptor diContract;

  final ZfaTestingContract testingContract;

  final ZfaWidgetBridgeDescriptor flutterBridge;

  static const ZfaLayerSpecLenses lenses = ZfaLayerSpecLenses();

  ZfaLayerSpecCopyWith get copyWith => _ZfaLayerSpecCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaLayerSpec &&
        ZorphyCollections.equals(this.publicExports, other.publicExports) &&
        this.persistence == other.persistence &&
        this.capabilities == other.capabilities &&
        this.links == other.links &&
        this.diContract == other.diContract &&
        this.testingContract == other.testingContract &&
        this.flutterBridge == other.flutterBridge;
  }

  @override
  int get hashCode => Object.hashAll([
    ZorphyCollections.hash(publicExports),
    persistence,
    capabilities,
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
      '/publicExports',
      violations,
    );
    if (list_publicExports != null) {
      final decoded_publicExports = <String>[];
      for (var i = 0; i < list_publicExports.length; i++) {
        final path_publicExports = '/publicExports' + '[$i]';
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
      '/persistence',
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
          _boundaryPrefix(error.violations, '/persistence'),
        ),
      );
    }
    final Object? raw_capabilities = rawMap['capabilities'];
    final ZfaCapabilityDescriptor? _capabilities =
        ZorphyPatchWire.enumByName<ZfaCapabilityDescriptor>(
          ZfaCapabilityDescriptor.values,
          raw_capabilities,
          '/capabilities',
          violations,
        );
    final Object? raw_links = rawMap['links'];
    final ZfaLinkDescriptor? _links =
        ZorphyPatchWire.enumByName<ZfaLinkDescriptor>(
          ZfaLinkDescriptor.values,
          raw_links,
          '/links',
          violations,
        );
    final Object? raw_diContract = rawMap['diContract'];
    ZfaDiBootstrapDescriptor? _diContract;
    final map_diContract = _boundaryObject(
      raw_diContract,
      '/diContract',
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
        (error) =>
            violations.addAll(_boundaryPrefix(error.violations, '/diContract')),
      );
    }
    final Object? raw_testingContract = rawMap['testingContract'];
    ZfaTestingContract? _testingContract;
    final map_testingContract = _boundaryObject(
      raw_testingContract,
      '/testingContract',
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
          _boundaryPrefix(error.violations, '/testingContract'),
        ),
      );
    }
    final Object? raw_flutterBridge = rawMap['flutterBridge'];
    ZfaWidgetBridgeDescriptor? _flutterBridge;
    final map_flutterBridge = _boundaryObject(
      raw_flutterBridge,
      '/flutterBridge',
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
          _boundaryPrefix(error.violations, '/flutterBridge'),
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
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaLayerSpec',
      );
    }
    final map = <String, Object?>{};
    map['publicExports'] = this.publicExports;
    map['persistence'] = this.persistence.toWire(
      depth: depth + 1,
      maxDepth: maxDepth,
    );
    map['capabilities'] = this.capabilities.name;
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
          path: '/persistence',
          get: (root) => root.persistence,
          set: (root, value) =>
              root.copyWith(persistence: value as ZfaPersistenceDescriptor),
        ).then(nested);
      }
      if (pointer.startsWith('/diContract/')) {
        final nested = ZfaDiBootstrapDescriptor.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaLayerSpec, ZfaDiBootstrapDescriptor>(
          path: '/diContract',
          get: (root) => root.diContract,
          set: (root, value) =>
              root.copyWith(diContract: value as ZfaDiBootstrapDescriptor),
        ).then(nested);
      }
      if (pointer.startsWith('/testingContract/')) {
        final nested = ZfaTestingContract.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaLayerSpec, ZfaTestingContract>(
          path: '/testingContract',
          get: (root) => root.testingContract,
          set: (root, value) =>
              root.copyWith(testingContract: value as ZfaTestingContract),
        ).then(nested);
      }
      if (pointer.startsWith('/flutterBridge/')) {
        final nested = ZfaWidgetBridgeDescriptor.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaLayerSpec, ZfaWidgetBridgeDescriptor>(
          path: '/flutterBridge',
          get: (root) => root.flutterBridge,
          set: (root, value) =>
              root.copyWith(flutterBridge: value as ZfaWidgetBridgeDescriptor),
        ).then(nested);
      }
    }
    return switch (pointer) {
      '/publicExports' => ZorphyLens<ZfaLayerSpec, Object?>(
        path: '/publicExports',
        get: (root) => root.publicExports,
        set: (root, value) =>
            root.copyWith(publicExports: value as List<String>),
      ),
      '/persistence' => ZorphyLens<ZfaLayerSpec, Object?>(
        path: '/persistence',
        get: (root) => root.persistence,
        set: (root, value) =>
            root.copyWith(persistence: value as ZfaPersistenceDescriptor),
      ),
      '/capabilities' => ZorphyLens<ZfaLayerSpec, Object?>(
        path: '/capabilities',
        get: (root) => root.capabilities,
        set: (root, value) =>
            root.copyWith(capabilities: value as ZfaCapabilityDescriptor),
      ),
      '/links' => ZorphyLens<ZfaLayerSpec, Object?>(
        path: '/links',
        get: (root) => root.links,
        set: (root, value) => root.copyWith(links: value as ZfaLinkDescriptor),
      ),
      '/diContract' => ZorphyLens<ZfaLayerSpec, Object?>(
        path: '/diContract',
        get: (root) => root.diContract,
        set: (root, value) =>
            root.copyWith(diContract: value as ZfaDiBootstrapDescriptor),
      ),
      '/testingContract' => ZorphyLens<ZfaLayerSpec, Object?>(
        path: '/testingContract',
        get: (root) => root.testingContract,
        set: (root, value) =>
            root.copyWith(testingContract: value as ZfaTestingContract),
      ),
      '/flutterBridge' => ZorphyLens<ZfaLayerSpec, Object?>(
        path: '/flutterBridge',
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
    ZfaCapabilityDescriptor? capabilities,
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
          : capabilities as ZfaCapabilityDescriptor,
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

  static ZfaLayerSpec single({int seed = 0}) {
    throw UnsupportedError(
      'ZfaLayerSpecMockData has no seedable value: persistence is ZfaPersistenceDescriptor, which this emitter cannot seed',
    );
  }

  static List<ZfaLayerSpec> list({int count = 10}) {
    return List<ZfaLayerSpec>.generate(count, (index) => single(seed: index));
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

/// Typed lenses over [HiveCePersistenceDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `HiveCePersistenceDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class HiveCePersistenceDescriptorLenses {
  const HiveCePersistenceDescriptorLenses();

  ZorphyLens<HiveCePersistenceDescriptor, String> get boxName =>
      const ZorphyLens<HiveCePersistenceDescriptor, String>(
        path: '/boxName',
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
        path: '/tasksTable',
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
        path: '/checkpointsTable',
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
        path: '/idempotencyTable',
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
        path: '/journalTable',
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
        path: '/outboxTable',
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
        path: '/directoryPath',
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
        path: '/schemaVersion',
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

/// Typed lenses over [ZfaDiBootstrapDescriptor] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaDiBootstrapDescriptor.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaDiBootstrapDescriptorLenses {
  const ZfaDiBootstrapDescriptorLenses();

  ZorphyLens<ZfaDiBootstrapDescriptor, String> get entrypoint =>
      const ZorphyLens<ZfaDiBootstrapDescriptor, String>(
        path: '/entrypoint',
        get: _getEntrypoint,
        set: _setEntrypoint,
      );

  static String _getEntrypoint(ZfaDiBootstrapDescriptor root) =>
      root.entrypoint;

  static ZfaDiBootstrapDescriptor _setEntrypoint(
    ZfaDiBootstrapDescriptor root,
    String value,
  ) => root.copyWith(entrypoint: value);

  ZorphyLens<ZfaDiBootstrapDescriptor, bool> get eagerSingletons =>
      const ZorphyLens<ZfaDiBootstrapDescriptor, bool>(
        path: '/eagerSingletons',
        get: _getEagerSingletons,
        set: _setEagerSingletons,
      );

  static bool _getEagerSingletons(ZfaDiBootstrapDescriptor root) =>
      root.eagerSingletons;

  static ZfaDiBootstrapDescriptor _setEagerSingletons(
    ZfaDiBootstrapDescriptor root,
    bool value,
  ) => root.copyWith(eagerSingletons: value);
}

/// Typed lenses over [ZfaTestingContract] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaTestingContract.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaTestingContractLenses {
  const ZfaTestingContractLenses();

  ZorphyLens<ZfaTestingContract, bool> get injectFakes =>
      const ZorphyLens<ZfaTestingContract, bool>(
        path: '/injectFakes',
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
        path: '/deterministicClock',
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
        path: '/mountPoint',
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
        path: '/hotReload',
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
        path: '/publicExports',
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
        path: '/persistence',
        get: _getPersistence,
        set: _setPersistence,
      );

  static ZfaPersistenceDescriptor _getPersistence(ZfaLayerSpec root) =>
      root.persistence;

  static ZfaLayerSpec _setPersistence(
    ZfaLayerSpec root,
    ZfaPersistenceDescriptor value,
  ) => root.copyWith(persistence: value);

  ZorphyLens<ZfaLayerSpec, ZfaCapabilityDescriptor> get capabilities =>
      const ZorphyLens<ZfaLayerSpec, ZfaCapabilityDescriptor>(
        path: '/capabilities',
        get: _getCapabilities,
        set: _setCapabilities,
      );

  static ZfaCapabilityDescriptor _getCapabilities(ZfaLayerSpec root) =>
      root.capabilities;

  static ZfaLayerSpec _setCapabilities(
    ZfaLayerSpec root,
    ZfaCapabilityDescriptor value,
  ) => root.copyWith(capabilities: value);

  ZorphyLens<ZfaLayerSpec, ZfaLinkDescriptor> get links =>
      const ZorphyLens<ZfaLayerSpec, ZfaLinkDescriptor>(
        path: '/links',
        get: _getLinks,
        set: _setLinks,
      );

  static ZfaLinkDescriptor _getLinks(ZfaLayerSpec root) => root.links;

  static ZfaLayerSpec _setLinks(ZfaLayerSpec root, ZfaLinkDescriptor value) =>
      root.copyWith(links: value);

  ZorphyLens<ZfaLayerSpec, ZfaDiBootstrapDescriptor> get diContract =>
      const ZorphyLens<ZfaLayerSpec, ZfaDiBootstrapDescriptor>(
        path: '/diContract',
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
        path: '/testingContract',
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
        path: '/flutterBridge',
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
        pointer: '/boxName',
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
        pointer: '/tasksTable',
        get: _getTasksTable,
        set: _setTasksTable,
      );

  static const ZorphyField<SqlitePersistenceDescriptor, String>
  checkpointsTable = ZorphyField<SqlitePersistenceDescriptor, String>(
    name: 'checkpointsTable',
    jsonKey: 'checkpointsTable',
    pointer: '/checkpointsTable',
    get: _getCheckpointsTable,
    set: _setCheckpointsTable,
  );

  static const ZorphyField<SqlitePersistenceDescriptor, String>
  idempotencyTable = ZorphyField<SqlitePersistenceDescriptor, String>(
    name: 'idempotencyTable',
    jsonKey: 'idempotencyTable',
    pointer: '/idempotencyTable',
    get: _getIdempotencyTable,
    set: _setIdempotencyTable,
  );

  static const ZorphyField<SqlitePersistenceDescriptor, String> journalTable =
      ZorphyField<SqlitePersistenceDescriptor, String>(
        name: 'journalTable',
        jsonKey: 'journalTable',
        pointer: '/journalTable',
        get: _getJournalTable,
        set: _setJournalTable,
      );

  static const ZorphyField<SqlitePersistenceDescriptor, String> outboxTable =
      ZorphyField<SqlitePersistenceDescriptor, String>(
        name: 'outboxTable',
        jsonKey: 'outboxTable',
        pointer: '/outboxTable',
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
        pointer: '/directoryPath',
        get: _getDirectoryPath,
        set: _setDirectoryPath,
      );

  static const ZorphyField<FileWalPersistenceDescriptor, int> schemaVersion =
      ZorphyField<FileWalPersistenceDescriptor, int>(
        name: 'schemaVersion',
        jsonKey: 'schemaVersion',
        pointer: '/schemaVersion',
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
        pointer: '/entrypoint',
        get: _getEntrypoint,
        set: _setEntrypoint,
      );

  static const ZorphyField<ZfaDiBootstrapDescriptor, bool> eagerSingletons =
      ZorphyField<ZfaDiBootstrapDescriptor, bool>(
        name: 'eagerSingletons',
        jsonKey: 'eagerSingletons',
        pointer: '/eagerSingletons',
        get: _getEagerSingletons,
        set: _setEagerSingletons,
      );

  static final List<ZorphyField<ZfaDiBootstrapDescriptor, Object?>> all =
      List.unmodifiable([entrypoint.asObject, eagerSingletons.asObject]);

  static String _getEntrypoint(ZfaDiBootstrapDescriptor root) =>
      root.entrypoint;

  static ZfaDiBootstrapDescriptor _setEntrypoint(
    ZfaDiBootstrapDescriptor root,
    String value,
  ) => root.copyWith(entrypoint: value);

  static bool _getEagerSingletons(ZfaDiBootstrapDescriptor root) =>
      root.eagerSingletons;

  static ZfaDiBootstrapDescriptor _setEagerSingletons(
    ZfaDiBootstrapDescriptor root,
    bool value,
  ) => root.copyWith(eagerSingletons: value);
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
        pointer: '/injectFakes',
        get: _getInjectFakes,
        set: _setInjectFakes,
      );

  static const ZorphyField<ZfaTestingContract, bool> deterministicClock =
      ZorphyField<ZfaTestingContract, bool>(
        name: 'deterministicClock',
        jsonKey: 'deterministicClock',
        pointer: '/deterministicClock',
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
        pointer: '/mountPoint',
        get: _getMountPoint,
        set: _setMountPoint,
      );

  static const ZorphyField<ZfaWidgetBridgeDescriptor, bool> hotReload =
      ZorphyField<ZfaWidgetBridgeDescriptor, bool>(
        name: 'hotReload',
        jsonKey: 'hotReload',
        pointer: '/hotReload',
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
        pointer: '/publicExports',
        get: _getPublicExports,
        set: _setPublicExports,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaPersistenceDescriptor> persistence =
      ZorphyField<ZfaLayerSpec, ZfaPersistenceDescriptor>(
        name: 'persistence',
        jsonKey: 'persistence',
        pointer: '/persistence',
        get: _getPersistence,
        set: _setPersistence,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaCapabilityDescriptor> capabilities =
      ZorphyField<ZfaLayerSpec, ZfaCapabilityDescriptor>(
        name: 'capabilities',
        jsonKey: 'capabilities',
        pointer: '/capabilities',
        get: _getCapabilities,
        set: _setCapabilities,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaLinkDescriptor> links =
      ZorphyField<ZfaLayerSpec, ZfaLinkDescriptor>(
        name: 'links',
        jsonKey: 'links',
        pointer: '/links',
        get: _getLinks,
        set: _setLinks,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaDiBootstrapDescriptor> diContract =
      ZorphyField<ZfaLayerSpec, ZfaDiBootstrapDescriptor>(
        name: 'diContract',
        jsonKey: 'diContract',
        pointer: '/diContract',
        get: _getDiContract,
        set: _setDiContract,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaTestingContract> testingContract =
      ZorphyField<ZfaLayerSpec, ZfaTestingContract>(
        name: 'testingContract',
        jsonKey: 'testingContract',
        pointer: '/testingContract',
        get: _getTestingContract,
        set: _setTestingContract,
      );

  static const ZorphyField<ZfaLayerSpec, ZfaWidgetBridgeDescriptor>
  flutterBridge = ZorphyField<ZfaLayerSpec, ZfaWidgetBridgeDescriptor>(
    name: 'flutterBridge',
    jsonKey: 'flutterBridge',
    pointer: '/flutterBridge',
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

  static ZfaCapabilityDescriptor _getCapabilities(ZfaLayerSpec root) =>
      root.capabilities;

  static ZfaLayerSpec _setCapabilities(
    ZfaLayerSpec root,
    ZfaCapabilityDescriptor value,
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
