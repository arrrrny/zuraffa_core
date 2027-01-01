// dart format width=80
part of 'zfa_sync_outbox.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaOutboxEntry
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaOutboxEntry({
    required this.entryId,
    required this.entityType,
    required this.entityKeyWire,
    required this.requestId,
    required this.patchWire,
    required this.createdAtMillis,
    this.attemptCount = 0,
    this.nextRetryAtMillis,
    this.lastError,
  });

  ZfaOutboxEntry.fromTrusted({
    required this.entryId,
    required this.entityType,
    required Map<String, Object?> entityKeyWire,
    required this.requestId,
    required Map<String, Object?> patchWire,
    required this.createdAtMillis,
    this.attemptCount = 0,
    this.nextRetryAtMillis,
    this.lastError,
  }) : entityKeyWire = Map<String, Object?>.unmodifiable(entityKeyWire),
       patchWire = Map<String, Object?>.unmodifiable(patchWire);

  final String entryId;

  final String entityType;

  final Map<String, Object?> entityKeyWire;

  final String requestId;

  final Map<String, Object?> patchWire;

  final int createdAtMillis;

  final int attemptCount;

  final int? nextRetryAtMillis;

  final String? lastError;

  static const ZfaOutboxEntryLenses lenses = ZfaOutboxEntryLenses();

  static const ZorphyValueDescriptor<ZfaOutboxEntry> descriptor =
      _ZfaOutboxEntryDescriptor._();

  static const String entryIdPointer = '/entryId';

  static const String entityTypePointer = '/entityType';

  static const String entityKeyWirePointer = '/entityKeyWire';

  static const String requestIdPointer = '/requestId';

  static const String patchWirePointer = '/patchWire';

  static const String createdAtMillisPointer = '/createdAtMillis';

  static const String attemptCountPointer = '/attemptCount';

  static const String nextRetryAtMillisPointer = '/nextRetryAtMillis';

  static const String lastErrorPointer = '/lastError';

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
        this.createdAtMillis == other.createdAtMillis &&
        this.attemptCount == other.attemptCount &&
        this.nextRetryAtMillis == other.nextRetryAtMillis &&
        this.lastError == other.lastError;
  }

  @override
  int get hashCode => Object.hashAll([
    entryId,
    entityType,
    ZorphyCollections.hash(entityKeyWire),
    requestId,
    ZorphyCollections.hash(patchWire),
    createdAtMillis,
    attemptCount,
    nextRetryAtMillis,
    lastError,
  ]);

  @override
  String toString() =>
      'ZfaOutboxEntry(entryId: ${entryId}, entityType: ${entityType}, entityKeyWire: ${entityKeyWire}, requestId: ${requestId}, patchWire: ${patchWire}, createdAtMillis: ${createdAtMillis}, attemptCount: ${attemptCount}, nextRetryAtMillis: ${nextRetryAtMillis}, lastError: ${lastError})';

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
          'attemptCount',
          'nextRetryAtMillis',
          'lastError',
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
      entryIdPointer,
      violations,
    );
    final Object? raw_entityType = rawMap['entityType'];
    final String? _entityType = _boundaryAs<String>(
      raw_entityType,
      entityTypePointer,
      violations,
    );
    final Object? raw_entityKeyWire = rawMap['entityKeyWire'];
    Map<String, Object?>? _entityKeyWire;
    final map_entityKeyWire = _boundaryObject(
      raw_entityKeyWire,
      entityKeyWirePointer,
      violations,
    );
    if (map_entityKeyWire != null) {
      final decoded_entityKeyWire = <String, Object?>{};
      for (final entry in map_entityKeyWire.entries) {
        final path_entityKeyWire =
            entityKeyWirePointer +
            '/' +
            ZorphyPatchWire.pointerToken(entry.key);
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
      requestIdPointer,
      violations,
    );
    final Object? raw_patchWire = rawMap['patchWire'];
    Map<String, Object?>? _patchWire;
    final map_patchWire = _boundaryObject(
      raw_patchWire,
      patchWirePointer,
      violations,
    );
    if (map_patchWire != null) {
      final decoded_patchWire = <String, Object?>{};
      for (final entry in map_patchWire.entries) {
        final path_patchWire =
            patchWirePointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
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
      createdAtMillisPointer,
      violations,
    );
    final Object? raw_attemptCount = rawMap['attemptCount'];
    int? _attemptCount;
    if (rawMap.containsKey('attemptCount')) {
      _attemptCount = _boundaryAs<int>(
        raw_attemptCount,
        attemptCountPointer,
        violations,
      );
    }
    final Object? raw_nextRetryAtMillis = rawMap['nextRetryAtMillis'];
    int? _nextRetryAtMillis;
    if (raw_nextRetryAtMillis != null) {
      _nextRetryAtMillis = _boundaryAs<int>(
        raw_nextRetryAtMillis,
        nextRetryAtMillisPointer,
        violations,
      );
    }
    final Object? raw_lastError = rawMap['lastError'];
    String? _lastError;
    if (raw_lastError != null) {
      _lastError = _boundaryAs<String>(
        raw_lastError,
        lastErrorPointer,
        violations,
      );
    }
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
        attemptCount: rawMap.containsKey('attemptCount')
            ? _attemptCount!
            : _zorphyDefault_attemptCount(),
        nextRetryAtMillis: _nextRetryAtMillis,
        lastError: _lastError,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaOutboxEntry',
      );
    }
    final map = <String, Object?>{};
    map['entryId'] = this.entryId;
    map['entityType'] = this.entityType;
    map['entityKeyWire'] = this.entityKeyWire;
    map['requestId'] = this.requestId;
    map['patchWire'] = this.patchWire;
    map['createdAtMillis'] = this.createdAtMillis;
    map['attemptCount'] = this.attemptCount;
    final _nextRetryAtMillis = this.nextRetryAtMillis;
    if (_nextRetryAtMillis != null) {
      map['nextRetryAtMillis'] = _nextRetryAtMillis;
    }
    final _lastError = this.lastError;
    if (_lastError != null) {
      map['lastError'] = _lastError;
    }
    return map;
  }

  static int _zorphyDefault_attemptCount() {
    return 0;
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
      entryIdPointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: entryIdPointer,
        get: (root) => root.entryId,
        set: (root, value) => root.copyWith(entryId: value as String),
      ),
      entityTypePointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: entityTypePointer,
        get: (root) => root.entityType,
        set: (root, value) => root.copyWith(entityType: value as String),
      ),
      entityKeyWirePointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: entityKeyWirePointer,
        get: (root) => root.entityKeyWire,
        set: (root, value) =>
            root.copyWith(entityKeyWire: value as Map<String, Object?>),
      ),
      requestIdPointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: requestIdPointer,
        get: (root) => root.requestId,
        set: (root, value) => root.copyWith(requestId: value as String),
      ),
      patchWirePointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: patchWirePointer,
        get: (root) => root.patchWire,
        set: (root, value) =>
            root.copyWith(patchWire: value as Map<String, Object?>),
      ),
      createdAtMillisPointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: createdAtMillisPointer,
        get: (root) => root.createdAtMillis,
        set: (root, value) => root.copyWith(createdAtMillis: value as int),
      ),
      attemptCountPointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: attemptCountPointer,
        get: (root) => root.attemptCount,
        set: (root, value) => root.copyWith(attemptCount: value as int),
      ),
      nextRetryAtMillisPointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: nextRetryAtMillisPointer,
        get: (root) => root.nextRetryAtMillis,
        set: (root, value) => root.copyWith(nextRetryAtMillis: value as int?),
      ),
      lastErrorPointer => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: lastErrorPointer,
        get: (root) => root.lastError,
        set: (root, value) => root.copyWith(lastError: value as String?),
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
    int? attemptCount,
    Object? nextRetryAtMillis = _sentinel,
    Object? lastError = _sentinel,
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
    Object? attemptCount,
    Object? nextRetryAtMillis = _sentinel,
    Object? lastError = _sentinel,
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
      attemptCount: attemptCount == null
          ? _value.attemptCount
          : attemptCount as int,
      nextRetryAtMillis: _zorphyCopyWithIdentical(nextRetryAtMillis, _sentinel)
          ? _value.nextRetryAtMillis
          : nextRetryAtMillis as int?,
      lastError: _zorphyCopyWithIdentical(lastError, _sentinel)
          ? _value.lastError
          : lastError as String?,
    );
  }
}

class ZfaOutboxEntryMockData {
  ZfaOutboxEntryMockData._();

  static ZfaOutboxEntry single({int seed = 0, int depth = 0}) {
    return ZfaOutboxEntry.fromTrusted(
      entryId: 'entryid-${seed}',
      entityType: 'entitytype-${seed}',
      entityKeyWire: {},
      requestId: 'requestid-${seed}',
      patchWire: {},
      createdAtMillis: seed % 97 + 537,
      attemptCount: seed % 97 + 458,
      nextRetryAtMillis: seed % 97 + 270,
      lastError: 'lasterror-${seed}',
    );
  }

  static ZfaOutboxEntry? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaOutboxEntry> list({int count = 10}) {
    return List<ZfaOutboxEntry>.generate(count, (index) => single(seed: index));
  }
}

class ZfaOutboxEntryWireFixtures {
  ZfaOutboxEntryWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaOutboxEntryMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('entryId'));
    maps.add(Map<String, Object?>.of(base)..['entryId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('entityType'));
    maps.add(Map<String, Object?>.of(base)..['entityType'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('entityKeyWire'));
    maps.add(Map<String, Object?>.of(base)..['entityKeyWire'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..remove('requestId'));
    maps.add(Map<String, Object?>.of(base)..['requestId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('patchWire'));
    maps.add(Map<String, Object?>.of(base)..['patchWire'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..remove('createdAtMillis'));
    maps.add(Map<String, Object?>.of(base)..['createdAtMillis'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['attemptCount'] = 'not-an-int');
    maps.add(
      Map<String, Object?>.of(base)..['nextRetryAtMillis'] = 'not-an-int',
    );
    maps.add(Map<String, Object?>.of(base)..['lastError'] = 12345);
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

/// Typed lenses over [ZfaOutboxEntry] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaOutboxEntry.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaOutboxEntryLenses {
  const ZfaOutboxEntryLenses();

  ZorphyLens<ZfaOutboxEntry, String> get entryId =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: ZfaOutboxEntry.entryIdPointer,
        get: _getEntryId,
        set: _setEntryId,
      );

  static String _getEntryId(ZfaOutboxEntry root) => root.entryId;

  static ZfaOutboxEntry _setEntryId(ZfaOutboxEntry root, String value) =>
      root.copyWith(entryId: value);

  ZorphyLens<ZfaOutboxEntry, String> get entityType =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: ZfaOutboxEntry.entityTypePointer,
        get: _getEntityType,
        set: _setEntityType,
      );

  static String _getEntityType(ZfaOutboxEntry root) => root.entityType;

  static ZfaOutboxEntry _setEntityType(ZfaOutboxEntry root, String value) =>
      root.copyWith(entityType: value);

  ZorphyLens<ZfaOutboxEntry, Map<String, Object?>> get entityKeyWire =>
      const ZorphyLens<ZfaOutboxEntry, Map<String, Object?>>(
        path: ZfaOutboxEntry.entityKeyWirePointer,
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
        path: ZfaOutboxEntry.requestIdPointer,
        get: _getRequestId,
        set: _setRequestId,
      );

  static String _getRequestId(ZfaOutboxEntry root) => root.requestId;

  static ZfaOutboxEntry _setRequestId(ZfaOutboxEntry root, String value) =>
      root.copyWith(requestId: value);

  ZorphyLens<ZfaOutboxEntry, Map<String, Object?>> get patchWire =>
      const ZorphyLens<ZfaOutboxEntry, Map<String, Object?>>(
        path: ZfaOutboxEntry.patchWirePointer,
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
        path: ZfaOutboxEntry.createdAtMillisPointer,
        get: _getCreatedAtMillis,
        set: _setCreatedAtMillis,
      );

  static int _getCreatedAtMillis(ZfaOutboxEntry root) => root.createdAtMillis;

  static ZfaOutboxEntry _setCreatedAtMillis(ZfaOutboxEntry root, int value) =>
      root.copyWith(createdAtMillis: value);

  ZorphyLens<ZfaOutboxEntry, int> get attemptCount =>
      const ZorphyLens<ZfaOutboxEntry, int>(
        path: ZfaOutboxEntry.attemptCountPointer,
        get: _getAttemptCount,
        set: _setAttemptCount,
      );

  static int _getAttemptCount(ZfaOutboxEntry root) => root.attemptCount;

  static ZfaOutboxEntry _setAttemptCount(ZfaOutboxEntry root, int value) =>
      root.copyWith(attemptCount: value);

  ZorphyLens<ZfaOutboxEntry, int?> get nextRetryAtMillis =>
      const ZorphyLens<ZfaOutboxEntry, int?>(
        path: ZfaOutboxEntry.nextRetryAtMillisPointer,
        get: _getNextRetryAtMillis,
        set: _setNextRetryAtMillis,
      );

  static int? _getNextRetryAtMillis(ZfaOutboxEntry root) =>
      root.nextRetryAtMillis;

  static ZfaOutboxEntry _setNextRetryAtMillis(
    ZfaOutboxEntry root,
    int? value,
  ) => root.copyWith(nextRetryAtMillis: value);

  ZorphyLens<ZfaOutboxEntry, String?> get lastError =>
      const ZorphyLens<ZfaOutboxEntry, String?>(
        path: ZfaOutboxEntry.lastErrorPointer,
        get: _getLastError,
        set: _setLastError,
      );

  static String? _getLastError(ZfaOutboxEntry root) => root.lastError;

  static ZfaOutboxEntry _setLastError(ZfaOutboxEntry root, String? value) =>
      root.copyWith(lastError: value);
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
        pointer: ZfaOutboxEntry.entryIdPointer,
        get: _getEntryId,
        set: _setEntryId,
      );

  static const ZorphyField<ZfaOutboxEntry, String> entityType =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'entityType',
        jsonKey: 'entityType',
        pointer: ZfaOutboxEntry.entityTypePointer,
        get: _getEntityType,
        set: _setEntityType,
      );

  static const ZorphyField<ZfaOutboxEntry, Map<String, Object?>> entityKeyWire =
      ZorphyField<ZfaOutboxEntry, Map<String, Object?>>(
        name: 'entityKeyWire',
        jsonKey: 'entityKeyWire',
        pointer: ZfaOutboxEntry.entityKeyWirePointer,
        get: _getEntityKeyWire,
        set: _setEntityKeyWire,
      );

  static const ZorphyField<ZfaOutboxEntry, String> requestId =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'requestId',
        jsonKey: 'requestId',
        pointer: ZfaOutboxEntry.requestIdPointer,
        get: _getRequestId,
        set: _setRequestId,
      );

  static const ZorphyField<ZfaOutboxEntry, Map<String, Object?>> patchWire =
      ZorphyField<ZfaOutboxEntry, Map<String, Object?>>(
        name: 'patchWire',
        jsonKey: 'patchWire',
        pointer: ZfaOutboxEntry.patchWirePointer,
        get: _getPatchWire,
        set: _setPatchWire,
      );

  static const ZorphyField<ZfaOutboxEntry, int> createdAtMillis =
      ZorphyField<ZfaOutboxEntry, int>(
        name: 'createdAtMillis',
        jsonKey: 'createdAtMillis',
        pointer: ZfaOutboxEntry.createdAtMillisPointer,
        get: _getCreatedAtMillis,
        set: _setCreatedAtMillis,
      );

  static const ZorphyField<ZfaOutboxEntry, int> attemptCount =
      ZorphyField<ZfaOutboxEntry, int>(
        name: 'attemptCount',
        jsonKey: 'attemptCount',
        pointer: ZfaOutboxEntry.attemptCountPointer,
        get: _getAttemptCount,
        set: _setAttemptCount,
      );

  static const ZorphyField<ZfaOutboxEntry, int?> nextRetryAtMillis =
      ZorphyField<ZfaOutboxEntry, int?>(
        name: 'nextRetryAtMillis',
        jsonKey: 'nextRetryAtMillis',
        pointer: ZfaOutboxEntry.nextRetryAtMillisPointer,
        get: _getNextRetryAtMillis,
        set: _setNextRetryAtMillis,
      );

  static const ZorphyField<ZfaOutboxEntry, String?> lastError =
      ZorphyField<ZfaOutboxEntry, String?>(
        name: 'lastError',
        jsonKey: 'lastError',
        pointer: ZfaOutboxEntry.lastErrorPointer,
        get: _getLastError,
        set: _setLastError,
      );

  static final List<ZorphyField<ZfaOutboxEntry, Object?>> all =
      List.unmodifiable([
        entryId.asObject,
        entityType.asObject,
        entityKeyWire.asObject,
        requestId.asObject,
        patchWire.asObject,
        createdAtMillis.asObject,
        attemptCount.asObject,
        nextRetryAtMillis.asObject,
        lastError.asObject,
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

  static int _getAttemptCount(ZfaOutboxEntry root) => root.attemptCount;

  static ZfaOutboxEntry _setAttemptCount(ZfaOutboxEntry root, int value) =>
      root.copyWith(attemptCount: value);

  static int? _getNextRetryAtMillis(ZfaOutboxEntry root) =>
      root.nextRetryAtMillis;

  static ZfaOutboxEntry _setNextRetryAtMillis(
    ZfaOutboxEntry root,
    int? value,
  ) => root.copyWith(nextRetryAtMillis: value);

  static String? _getLastError(ZfaOutboxEntry root) => root.lastError;

  static ZfaOutboxEntry _setLastError(ZfaOutboxEntry root, String? value) =>
      root.copyWith(lastError: value);
}

/// The reflection-free value descriptor for [ZfaOutboxEntry] (arrrrny/zorphy#1167).
final class _ZfaOutboxEntryDescriptor
    implements ZorphyValueDescriptor<ZfaOutboxEntry> {
  const _ZfaOutboxEntryDescriptor._();

  static final List<ZorphyDescriptorField<ZfaOutboxEntry, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'entryId',
      (entity) => entity.entryId,
      (entity, value) => entity.copyWith(entryId: value as String),
    )),
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'entityType',
      (entity) => entity.entityType,
      (entity, value) => entity.copyWith(entityType: value as String),
    )),
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'entityKeyWire',
      (entity) => entity.entityKeyWire,
      (entity, value) =>
          entity.copyWith(entityKeyWire: value as Map<String, Object?>),
    )),
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'requestId',
      (entity) => entity.requestId,
      (entity, value) => entity.copyWith(requestId: value as String),
    )),
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'patchWire',
      (entity) => entity.patchWire,
      (entity, value) =>
          entity.copyWith(patchWire: value as Map<String, Object?>),
    )),
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'createdAtMillis',
      (entity) => entity.createdAtMillis,
      (entity, value) => entity.copyWith(createdAtMillis: value as int),
    )),
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'attemptCount',
      (entity) => entity.attemptCount,
      (entity, value) => entity.copyWith(attemptCount: value as int),
    )),
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'nextRetryAtMillis',
      (entity) => entity.nextRetryAtMillis,
      (entity, value) => entity.copyWith(nextRetryAtMillis: value as int?),
    )),
    (ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
      'lastError',
      (entity) => entity.lastError,
      (entity, value) => entity.copyWith(lastError: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaOutboxEntry.entryIdPointer,
    ZfaOutboxEntry.entityTypePointer,
    ZfaOutboxEntry.entityKeyWirePointer,
    ZfaOutboxEntry.requestIdPointer,
    ZfaOutboxEntry.patchWirePointer,
    ZfaOutboxEntry.createdAtMillisPointer,
    ZfaOutboxEntry.attemptCountPointer,
    ZfaOutboxEntry.nextRetryAtMillisPointer,
    ZfaOutboxEntry.lastErrorPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaOutboxEntry.entryIdPointer,
    ZfaOutboxEntry.entityTypePointer,
    ZfaOutboxEntry.entityKeyWirePointer,
    ZfaOutboxEntry.requestIdPointer,
    ZfaOutboxEntry.patchWirePointer,
    ZfaOutboxEntry.createdAtMillisPointer,
    ZfaOutboxEntry.attemptCountPointer,
    ZfaOutboxEntry.nextRetryAtMillisPointer,
    ZfaOutboxEntry.lastErrorPointer,
  ];

  String get typeName {
    return 'ZfaOutboxEntry';
  }

  List<ZorphyDescriptorField<ZfaOutboxEntry, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'entryId',
        (entity) => entity.entryId,
        (entity, value) => entity.copyWith(entryId: value as String),
      ),
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'entityType',
        (entity) => entity.entityType,
        (entity, value) => entity.copyWith(entityType: value as String),
      ),
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'entityKeyWire',
        (entity) => entity.entityKeyWire,
        (entity, value) =>
            entity.copyWith(entityKeyWire: value as Map<String, Object?>),
      ),
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'requestId',
        (entity) => entity.requestId,
        (entity, value) => entity.copyWith(requestId: value as String),
      ),
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'patchWire',
        (entity) => entity.patchWire,
        (entity, value) =>
            entity.copyWith(patchWire: value as Map<String, Object?>),
      ),
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'createdAtMillis',
        (entity) => entity.createdAtMillis,
        (entity, value) => entity.copyWith(createdAtMillis: value as int),
      ),
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'attemptCount',
        (entity) => entity.attemptCount,
        (entity, value) => entity.copyWith(attemptCount: value as int),
      ),
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'nextRetryAtMillis',
        (entity) => entity.nextRetryAtMillis,
        (entity, value) => entity.copyWith(nextRetryAtMillis: value as int?),
      ),
      ZorphyDescriptorField<ZfaOutboxEntry, Object?>(
        'lastError',
        (entity) => entity.lastError,
        (entity, value) => entity.copyWith(lastError: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaOutboxEntry entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaOutboxEntry> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaOutboxEntry.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaOutboxEntry, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaOutboxEntry, Object?>? _descriptorByPointer(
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
