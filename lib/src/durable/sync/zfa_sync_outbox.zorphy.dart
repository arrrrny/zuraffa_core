// dart format width=80
part of 'zfa_sync_outbox.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class ZfaOutboxEntry implements ZorphyValueBase {
  ZfaOutboxEntry.fromTrusted({
    required this.entryId,
    required this.entityType,
    required Map<String, Object?> entityKeyWire,
    required this.requestId,
    required Map<String, Object?> patchWire,
    required this.createdAtMillis,
  }) : entityKeyWire = Map<String, Object?>.of(entityKeyWire),
       patchWire = Map<String, Object?>.of(patchWire);

  final String entryId;

  final String entityType;

  final Map<String, Object?> entityKeyWire;

  final String requestId;

  final Map<String, Object?> patchWire;

  final int createdAtMillis;

  static const ZfaOutboxEntryLenses lenses = ZfaOutboxEntryLenses();

  ZfaOutboxEntryCopyWith get copyWith => _ZfaOutboxEntryCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaOutboxEntry &&
        this.entryId == other.entryId &&
        this.entityType == other.entityType &&
        ZorphyCollections.equals(this.entityKeyWire, other.entityKeyWire) &&
        this.requestId == other.requestId &&
        ZorphyCollections.equals(this.patchWire, other.patchWire) &&
        this.createdAtMillis == other.createdAtMillis;
  }

  @override
  int get hashCode => Object.hashAll([
    entryId,
    entityType,
    ZorphyCollections.hash(entityKeyWire),
    requestId,
    ZorphyCollections.hash(patchWire),
    createdAtMillis,
  ]);

  @override
  String toString() =>
      'ZfaOutboxEntry(entryId: ${entryId}, entityType: ${entityType}, entityKeyWire: ${entityKeyWire}, requestId: ${requestId}, patchWire: ${patchWire}, createdAtMillis: ${createdAtMillis})';

  static ZorphyBoundaryResult<ZfaOutboxEntry> fromWire(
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
      return BoundaryErr<ZfaOutboxEntry>(
        targetType: 'ZfaOutboxEntry',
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
          'entryId',
          'entityType',
          'entityKeyWire',
          'requestId',
          'patchWire',
          'createdAtMillis',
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
    final Object? raw_entryId = rawMap['entryId'];
    final String? _entryId = _boundaryAs<String>(
      raw_entryId,
      '/entryId',
      violations,
    );
    final Object? raw_entityType = rawMap['entityType'];
    final String? _entityType = _boundaryAs<String>(
      raw_entityType,
      '/entityType',
      violations,
    );
    final Object? raw_entityKeyWire = rawMap['entityKeyWire'];
    Map<String, Object?>? _entityKeyWire;
    final map_entityKeyWire = _boundaryObject(
      raw_entityKeyWire,
      '/entityKeyWire',
      violations,
    );
    if (map_entityKeyWire != null) {
      final decoded_entityKeyWire = <String, Object?>{};
      for (final entry in map_entityKeyWire.entries) {
        final path_entityKeyWire =
            '/entityKeyWire' + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_entityKeyWire[entry.key] == null) {
          decoded_entityKeyWire[entry.key] = null;
        } else {
          final element_entityKeyWire = _boundaryAs<Object?>(
            map_entityKeyWire[entry.key],
            path_entityKeyWire,
            violations,
          );
          if (element_entityKeyWire != null) {
            decoded_entityKeyWire[entry.key] = element_entityKeyWire;
          }
        }
      }
      _entityKeyWire = decoded_entityKeyWire;
    }
    final Object? raw_requestId = rawMap['requestId'];
    final String? _requestId = _boundaryAs<String>(
      raw_requestId,
      '/requestId',
      violations,
    );
    final Object? raw_patchWire = rawMap['patchWire'];
    Map<String, Object?>? _patchWire;
    final map_patchWire = _boundaryObject(
      raw_patchWire,
      '/patchWire',
      violations,
    );
    if (map_patchWire != null) {
      final decoded_patchWire = <String, Object?>{};
      for (final entry in map_patchWire.entries) {
        final path_patchWire =
            '/patchWire' + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_patchWire[entry.key] == null) {
          decoded_patchWire[entry.key] = null;
        } else {
          final element_patchWire = _boundaryAs<Object?>(
            map_patchWire[entry.key],
            path_patchWire,
            violations,
          );
          if (element_patchWire != null) {
            decoded_patchWire[entry.key] = element_patchWire;
          }
        }
      }
      _patchWire = decoded_patchWire;
    }
    final Object? raw_createdAtMillis = rawMap['createdAtMillis'];
    final int? _createdAtMillis = _boundaryAs<int>(
      raw_createdAtMillis,
      '/createdAtMillis',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaOutboxEntry>(
        targetType: 'ZfaOutboxEntry',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaOutboxEntry>(
      ZfaOutboxEntry.fromTrusted(
        entryId: _entryId!,
        entityType: _entityType!,
        entityKeyWire: _entityKeyWire!,
        requestId: _requestId!,
        patchWire: _patchWire!,
        createdAtMillis: _createdAtMillis!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaOutboxEntry',
      );
    }
    final map = <String, Object?>{};
    map['entryId'] = this.entryId;
    map['entityType'] = this.entityType;
    map['entityKeyWire'] = this.entityKeyWire;
    map['requestId'] = this.requestId;
    map['patchWire'] = this.patchWire;
    map['createdAtMillis'] = this.createdAtMillis;
    return map;
  }

  static ZorphyBoundaryResult<ZfaOutboxEntry> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaOutboxEntry.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaOutboxEntry].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaOutboxEntry, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      '/entryId' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/entryId',
        get: (root) => root.entryId,
        set: (root, value) => root.copyWith(entryId: value as String),
      ),
      '/entityType' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/entityType',
        get: (root) => root.entityType,
        set: (root, value) => root.copyWith(entityType: value as String),
      ),
      '/entityKeyWire' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/entityKeyWire',
        get: (root) => root.entityKeyWire,
        set: (root, value) =>
            root.copyWith(entityKeyWire: value as Map<String, Object?>),
      ),
      '/requestId' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/requestId',
        get: (root) => root.requestId,
        set: (root, value) => root.copyWith(requestId: value as String),
      ),
      '/patchWire' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/patchWire',
        get: (root) => root.patchWire,
        set: (root, value) =>
            root.copyWith(patchWire: value as Map<String, Object?>),
      ),
      '/createdAtMillis' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/createdAtMillis',
        get: (root) => root.createdAtMillis,
        set: (root, value) => root.copyWith(createdAtMillis: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaOutboxEntryCopyWith {
  ZfaOutboxEntry call({
    String? entryId,
    String? entityType,
    Map<String, Object?>? entityKeyWire,
    String? requestId,
    Map<String, Object?>? patchWire,
    int? createdAtMillis,
  });
}

final class _ZfaOutboxEntryCopyWith implements ZfaOutboxEntryCopyWith {
  const _ZfaOutboxEntryCopyWith(this._value);

  final ZfaOutboxEntry _value;

  @override
  ZfaOutboxEntry call({
    Object? entryId,
    Object? entityType,
    Object? entityKeyWire,
    Object? requestId,
    Object? patchWire,
    Object? createdAtMillis,
  }) {
    _value;
    return ZfaOutboxEntry.fromTrusted(
      entryId: entryId == null ? _value.entryId : entryId as String,
      entityType: entityType == null ? _value.entityType : entityType as String,
      entityKeyWire: entityKeyWire == null
          ? _value.entityKeyWire
          : entityKeyWire as Map<String, Object?>,
      requestId: requestId == null ? _value.requestId : requestId as String,
      patchWire: patchWire == null
          ? _value.patchWire
          : patchWire as Map<String, Object?>,
      createdAtMillis: createdAtMillis == null
          ? _value.createdAtMillis
          : createdAtMillis as int,
    );
  }
}

class ZfaOutboxEntryMockData {
  ZfaOutboxEntryMockData._();

  static ZfaOutboxEntry single({int seed = 0}) {
    return ZfaOutboxEntry.fromTrusted(
      entryId: 'entryid-${seed}',
      entityType: 'entitytype-${seed}',
      entityKeyWire: {},
      requestId: 'requestid-${seed}',
      patchWire: {},
      createdAtMillis: seed % 97 + 537,
    );
  }

  static List<ZfaOutboxEntry> list({int count = 10}) {
    return List<ZfaOutboxEntry>.generate(count, (index) => single(seed: index));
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

/// Typed lenses over [ZfaOutboxEntry] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaOutboxEntry.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaOutboxEntryLenses {
  const ZfaOutboxEntryLenses();

  ZorphyLens<ZfaOutboxEntry, String> get entryId =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: '/entryId',
        get: _getEntryId,
        set: _setEntryId,
      );

  static String _getEntryId(ZfaOutboxEntry root) => root.entryId;

  static ZfaOutboxEntry _setEntryId(ZfaOutboxEntry root, String value) =>
      root.copyWith(entryId: value);

  ZorphyLens<ZfaOutboxEntry, String> get entityType =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: '/entityType',
        get: _getEntityType,
        set: _setEntityType,
      );

  static String _getEntityType(ZfaOutboxEntry root) => root.entityType;

  static ZfaOutboxEntry _setEntityType(ZfaOutboxEntry root, String value) =>
      root.copyWith(entityType: value);

  ZorphyLens<ZfaOutboxEntry, Map<String, Object?>> get entityKeyWire =>
      const ZorphyLens<ZfaOutboxEntry, Map<String, Object?>>(
        path: '/entityKeyWire',
        get: _getEntityKeyWire,
        set: _setEntityKeyWire,
      );

  static Map<String, Object?> _getEntityKeyWire(ZfaOutboxEntry root) =>
      root.entityKeyWire;

  static ZfaOutboxEntry _setEntityKeyWire(
    ZfaOutboxEntry root,
    Map<String, Object?> value,
  ) => root.copyWith(entityKeyWire: value);

  ZorphyLens<ZfaOutboxEntry, String> get requestId =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: '/requestId',
        get: _getRequestId,
        set: _setRequestId,
      );

  static String _getRequestId(ZfaOutboxEntry root) => root.requestId;

  static ZfaOutboxEntry _setRequestId(ZfaOutboxEntry root, String value) =>
      root.copyWith(requestId: value);

  ZorphyLens<ZfaOutboxEntry, Map<String, Object?>> get patchWire =>
      const ZorphyLens<ZfaOutboxEntry, Map<String, Object?>>(
        path: '/patchWire',
        get: _getPatchWire,
        set: _setPatchWire,
      );

  static Map<String, Object?> _getPatchWire(ZfaOutboxEntry root) =>
      root.patchWire;

  static ZfaOutboxEntry _setPatchWire(
    ZfaOutboxEntry root,
    Map<String, Object?> value,
  ) => root.copyWith(patchWire: value);

  ZorphyLens<ZfaOutboxEntry, int> get createdAtMillis =>
      const ZorphyLens<ZfaOutboxEntry, int>(
        path: '/createdAtMillis',
        get: _getCreatedAtMillis,
        set: _setCreatedAtMillis,
      );

  static int _getCreatedAtMillis(ZfaOutboxEntry root) => root.createdAtMillis;

  static ZfaOutboxEntry _setCreatedAtMillis(ZfaOutboxEntry root, int value) =>
      root.copyWith(createdAtMillis: value);
}

/// Typed field descriptors over [ZfaOutboxEntry] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaOutboxEntryFields.all`.
abstract final class ZfaOutboxEntryFields {
  static const ZorphyField<ZfaOutboxEntry, String> entryId =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'entryId',
        jsonKey: 'entryId',
        pointer: '/entryId',
        get: _getEntryId,
        set: _setEntryId,
      );

  static const ZorphyField<ZfaOutboxEntry, String> entityType =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'entityType',
        jsonKey: 'entityType',
        pointer: '/entityType',
        get: _getEntityType,
        set: _setEntityType,
      );

  static const ZorphyField<ZfaOutboxEntry, Map<String, Object?>> entityKeyWire =
      ZorphyField<ZfaOutboxEntry, Map<String, Object?>>(
        name: 'entityKeyWire',
        jsonKey: 'entityKeyWire',
        pointer: '/entityKeyWire',
        get: _getEntityKeyWire,
        set: _setEntityKeyWire,
      );

  static const ZorphyField<ZfaOutboxEntry, String> requestId =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'requestId',
        jsonKey: 'requestId',
        pointer: '/requestId',
        get: _getRequestId,
        set: _setRequestId,
      );

  static const ZorphyField<ZfaOutboxEntry, Map<String, Object?>> patchWire =
      ZorphyField<ZfaOutboxEntry, Map<String, Object?>>(
        name: 'patchWire',
        jsonKey: 'patchWire',
        pointer: '/patchWire',
        get: _getPatchWire,
        set: _setPatchWire,
      );

  static const ZorphyField<ZfaOutboxEntry, int> createdAtMillis =
      ZorphyField<ZfaOutboxEntry, int>(
        name: 'createdAtMillis',
        jsonKey: 'createdAtMillis',
        pointer: '/createdAtMillis',
        get: _getCreatedAtMillis,
        set: _setCreatedAtMillis,
      );

  static final List<ZorphyField<ZfaOutboxEntry, Object?>> all =
      List.unmodifiable([
        entryId.asObject,
        entityType.asObject,
        entityKeyWire.asObject,
        requestId.asObject,
        patchWire.asObject,
        createdAtMillis.asObject,
      ]);

  static String _getEntryId(ZfaOutboxEntry root) => root.entryId;

  static ZfaOutboxEntry _setEntryId(ZfaOutboxEntry root, String value) =>
      root.copyWith(entryId: value);

  static String _getEntityType(ZfaOutboxEntry root) => root.entityType;

  static ZfaOutboxEntry _setEntityType(ZfaOutboxEntry root, String value) =>
      root.copyWith(entityType: value);

  static Map<String, Object?> _getEntityKeyWire(ZfaOutboxEntry root) =>
      root.entityKeyWire;

  static ZfaOutboxEntry _setEntityKeyWire(
    ZfaOutboxEntry root,
    Map<String, Object?> value,
  ) => root.copyWith(entityKeyWire: value);

  static String _getRequestId(ZfaOutboxEntry root) => root.requestId;

  static ZfaOutboxEntry _setRequestId(ZfaOutboxEntry root, String value) =>
      root.copyWith(requestId: value);

  static Map<String, Object?> _getPatchWire(ZfaOutboxEntry root) =>
      root.patchWire;

  static ZfaOutboxEntry _setPatchWire(
    ZfaOutboxEntry root,
    Map<String, Object?> value,
  ) => root.copyWith(patchWire: value);

  static int _getCreatedAtMillis(ZfaOutboxEntry root) => root.createdAtMillis;

  static ZfaOutboxEntry _setCreatedAtMillis(ZfaOutboxEntry root, int value) =>
      root.copyWith(createdAtMillis: value);
}
