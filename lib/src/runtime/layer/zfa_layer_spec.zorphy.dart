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
          expected:
              'String (one of: in_memory_persistence_descriptor, hive_ce_persistence_descriptor, sqlite_persistence_descriptor, file_wal_persistence_descriptor)',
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
    implements ZorphyUnionBase {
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
    implements ZorphyUnionBase {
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
