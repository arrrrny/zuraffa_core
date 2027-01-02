// dart format width=80
part of 'zfa_incident_bundle.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaIncidentBundle
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaIncidentBundle({
    required this.schemaVersion,
    required this.createdAt,
    required this.appVersion,
    this.bootId,
    required this.clockEpoch,
    required this.connectivity,
    this.marketContext,
    required this.storeRevisions,
    this.failure,
    required this.droppedRecords,
    required this.records,
  });

  ZfaIncidentBundle.fromTrusted({
    required this.schemaVersion,
    required this.createdAt,
    required this.appVersion,
    this.bootId,
    required this.clockEpoch,
    required this.connectivity,
    this.marketContext,
    required Map<String, String> storeRevisions,
    this.failure,
    required this.droppedRecords,
    required List<ZfaFlightRecord> records,
  }) : storeRevisions = Map<String, String>.unmodifiable(storeRevisions),
       records = List<ZfaFlightRecord>.unmodifiable(records);

  final String schemaVersion;

  final DateTime createdAt;

  final String appVersion;

  final String? bootId;

  final DateTime clockEpoch;

  final String connectivity;

  final ZfaMarketContext? marketContext;

  final Map<String, String> storeRevisions;

  final AppFailure? failure;

  final int droppedRecords;

  final List<ZfaFlightRecord> records;

  static const ZfaIncidentBundleLenses lenses = ZfaIncidentBundleLenses();

  static const ZorphyValueDescriptor<ZfaIncidentBundle> descriptor =
      _ZfaIncidentBundleDescriptor._();

  static const String schemaVersionPointer = '/schemaVersion';

  static const String createdAtPointer = '/createdAt';

  static const String appVersionPointer = '/appVersion';

  static const String bootIdPointer = '/bootId';

  static const String clockEpochPointer = '/clockEpoch';

  static const String connectivityPointer = '/connectivity';

  static const String marketContextPointer = '/marketContext';

  static const String storeRevisionsPointer = '/storeRevisions';

  static const String failurePointer = '/failure';

  static const String droppedRecordsPointer = '/droppedRecords';

  static const String recordsPointer = '/records';

  ZfaIncidentBundleCopyWith get copyWith => _ZfaIncidentBundleCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaIncidentBundle &&
        this.schemaVersion == other.schemaVersion &&
        this.createdAt == other.createdAt &&
        this.appVersion == other.appVersion &&
        this.bootId == other.bootId &&
        this.clockEpoch == other.clockEpoch &&
        this.connectivity == other.connectivity &&
        this.marketContext == other.marketContext &&
        ZorphyCollections.equals(this.storeRevisions, other.storeRevisions) &&
        this.failure == other.failure &&
        this.droppedRecords == other.droppedRecords &&
        ZorphyCollections.equals(this.records, other.records);
  }

  @override
  int get hashCode => Object.hashAll([
    schemaVersion,
    createdAt,
    appVersion,
    bootId,
    clockEpoch,
    connectivity,
    marketContext,
    ZorphyCollections.hash(storeRevisions),
    failure,
    droppedRecords,
    ZorphyCollections.hash(records),
  ]);

  @override
  String toString() =>
      'ZfaIncidentBundle(schemaVersion: ${schemaVersion}, createdAt: ${createdAt}, appVersion: ${appVersion}, bootId: ${bootId}, clockEpoch: ${clockEpoch}, connectivity: ${connectivity}, marketContext: ${marketContext}, storeRevisions: ${storeRevisions}, failure: ${failure}, droppedRecords: ${droppedRecords}, records: ${records})';

  static ZorphyBoundaryResult<ZfaIncidentBundle> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    var rawMap = raw;
    if (depth > maxDepth) {
      return BoundaryErr<ZfaIncidentBundle>(
        targetType: 'ZfaIncidentBundle',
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
          'schemaVersion',
          'createdAt',
          'appVersion',
          'bootId',
          'clockEpoch',
          'connectivity',
          'marketContext',
          'storeRevisions',
          'failure',
          'droppedRecords',
          'records',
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
    final Object? raw_schemaVersion = rawMap['schemaVersion'];
    final String? _schemaVersion = _boundaryAs<String>(
      raw_schemaVersion,
      schemaVersionPointer,
      violations,
    );
    final Object? raw_createdAt = rawMap['createdAt'];
    final DateTime? _createdAt = _boundaryDateTime(
      raw_createdAt,
      createdAtPointer,
      violations,
    );
    final Object? raw_appVersion = rawMap['appVersion'];
    final String? _appVersion = _boundaryAs<String>(
      raw_appVersion,
      appVersionPointer,
      violations,
    );
    final Object? raw_bootId = rawMap['bootId'];
    String? _bootId;
    if (raw_bootId != null) {
      _bootId = _boundaryAs<String>(raw_bootId, bootIdPointer, violations);
    }
    final Object? raw_clockEpoch = rawMap['clockEpoch'];
    final DateTime? _clockEpoch = _boundaryDateTime(
      raw_clockEpoch,
      clockEpochPointer,
      violations,
    );
    final Object? raw_connectivity = rawMap['connectivity'];
    final String? _connectivity = _boundaryAs<String>(
      raw_connectivity,
      connectivityPointer,
      violations,
    );
    final Object? raw_marketContext = rawMap['marketContext'];
    ZfaMarketContext? _marketContext;
    if (raw_marketContext != null) {
      final map_marketContext = _boundaryObject(
        raw_marketContext,
        marketContextPointer,
        violations,
      );
      if (map_marketContext != null) {
        ZfaMarketContext.fromWire(
          map_marketContext,
          mode: mode,
          depth: depth + 1,
          maxDepth: maxDepth,
        ).fold(
          (value) {
            _marketContext = value;
          },
          (error) => violations.addAll(
            _boundaryPrefix(error.violations, marketContextPointer),
          ),
        );
      }
    }
    final Object? raw_storeRevisions = rawMap['storeRevisions'];
    Map<String, String>? _storeRevisions;
    final map_storeRevisions = _boundaryObject(
      raw_storeRevisions,
      storeRevisionsPointer,
      violations,
    );
    if (map_storeRevisions != null) {
      final decoded_storeRevisions = <String, String>{};
      for (final entry in map_storeRevisions.entries) {
        final path_storeRevisions =
            storeRevisionsPointer +
            '/' +
            ZorphyPatchWire.pointerToken(entry.key);
        final element_storeRevisions = _boundaryAs<String>(
          map_storeRevisions[entry.key],
          path_storeRevisions,
          violations,
        );
        if (element_storeRevisions != null) {
          decoded_storeRevisions[entry.key] = element_storeRevisions;
        }
      }
      _storeRevisions = decoded_storeRevisions;
    }
    final Object? raw_failure = rawMap['failure'];
    AppFailure? _failure;
    if (raw_failure != null) {
      final map_failure = _boundaryObject(
        raw_failure,
        failurePointer,
        violations,
      );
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
          (error) => violations.addAll(
            _boundaryPrefix(error.violations, failurePointer),
          ),
        );
      }
    }
    final Object? raw_droppedRecords = rawMap['droppedRecords'];
    final int? _droppedRecords = _boundaryAs<int>(
      raw_droppedRecords,
      droppedRecordsPointer,
      violations,
    );
    final Object? raw_records = rawMap['records'];
    List<ZfaFlightRecord>? _records;
    final list_records = _boundaryList(raw_records, recordsPointer, violations);
    if (list_records != null) {
      final decoded_records = <ZfaFlightRecord>[];
      for (var i = 0; i < list_records.length; i++) {
        final path_records = recordsPointer + '[$i]';
        final element_records = _boundaryObject(
          list_records[i],
          path_records,
          violations,
        );
        if (element_records != null) {
          ZfaFlightRecord.fromWire(
            element_records,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_records.add(value),
            (error) => violations.addAll(
              _boundaryPrefix(error.violations, path_records),
            ),
          );
        }
      }
      _records = decoded_records;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaIncidentBundle>(
        targetType: 'ZfaIncidentBundle',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaIncidentBundle>(
      ZfaIncidentBundle.fromTrusted(
        schemaVersion: _schemaVersion!,
        createdAt: _createdAt!,
        appVersion: _appVersion!,
        bootId: _bootId,
        clockEpoch: _clockEpoch!,
        connectivity: _connectivity!,
        marketContext: _marketContext,
        storeRevisions: _storeRevisions!,
        failure: _failure,
        droppedRecords: _droppedRecords!,
        records: _records!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaIncidentBundle',
      );
    }
    final map = <String, Object?>{};
    map['schemaVersion'] = this.schemaVersion;
    map['createdAt'] = this.createdAt.toIso8601String();
    map['appVersion'] = this.appVersion;
    final _bootId = this.bootId;
    if (_bootId != null) {
      map['bootId'] = _bootId;
    }
    map['clockEpoch'] = this.clockEpoch.toIso8601String();
    map['connectivity'] = this.connectivity;
    final _marketContext = this.marketContext;
    if (_marketContext != null) {
      map['marketContext'] = _marketContext.toWire(
        depth: depth + 1,
        maxDepth: maxDepth,
      );
    }
    map['storeRevisions'] = this.storeRevisions;
    final _failure = this.failure;
    if (_failure != null) {
      map['failure'] = _failure.toWire(depth: depth + 1, maxDepth: maxDepth);
    }
    map['droppedRecords'] = this.droppedRecords;
    map['records'] = this.records
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    return map;
  }

  static ZorphyBoundaryResult<ZfaIncidentBundle> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaIncidentBundle.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaIncidentBundle].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaIncidentBundle, Object?>? resolvePath(String pointer) {
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/marketContext/')) {
        final nested = ZfaMarketContext.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaIncidentBundle, Object?>(
          path: marketContextPointer + nested.path,
          get: (root) {
            final marketContext = root.marketContext;
            return marketContext == null ? null : nested.get(marketContext);
          },
          set: (root, value) {
            final marketContext = root.marketContext;
            if (marketContext == null) return root;
            if (value == null) return root;
            return root.copyWith(
              marketContext: nested.set(marketContext, value),
            );
          },
        );
      }
      if (pointer.startsWith('/failure/')) {
        final nested = AppFailure.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaIncidentBundle, Object?>(
          path: failurePointer + nested.path,
          get: (root) {
            final failure = root.failure;
            return failure == null ? null : nested.get(failure);
          },
          set: (root, value) {
            final failure = root.failure;
            if (failure == null) return root;
            if (value == null) return root;
            return root.copyWith(failure: nested.set(failure, value));
          },
        );
      }
    }
    return switch (pointer) {
      schemaVersionPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: schemaVersionPointer,
        get: (root) => root.schemaVersion,
        set: (root, value) => root.copyWith(schemaVersion: value as String),
      ),
      createdAtPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: createdAtPointer,
        get: (root) => root.createdAt,
        set: (root, value) => root.copyWith(createdAt: value as DateTime),
      ),
      appVersionPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: appVersionPointer,
        get: (root) => root.appVersion,
        set: (root, value) => root.copyWith(appVersion: value as String),
      ),
      bootIdPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: bootIdPointer,
        get: (root) => root.bootId,
        set: (root, value) => root.copyWith(bootId: value as String?),
      ),
      clockEpochPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: clockEpochPointer,
        get: (root) => root.clockEpoch,
        set: (root, value) => root.copyWith(clockEpoch: value as DateTime),
      ),
      connectivityPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: connectivityPointer,
        get: (root) => root.connectivity,
        set: (root, value) => root.copyWith(connectivity: value as String),
      ),
      marketContextPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: marketContextPointer,
        get: (root) => root.marketContext,
        set: (root, value) =>
            root.copyWith(marketContext: value as ZfaMarketContext?),
      ),
      storeRevisionsPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: storeRevisionsPointer,
        get: (root) => root.storeRevisions,
        set: (root, value) =>
            root.copyWith(storeRevisions: value as Map<String, String>),
      ),
      failurePointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: failurePointer,
        get: (root) => root.failure,
        set: (root, value) => root.copyWith(failure: value as AppFailure?),
      ),
      droppedRecordsPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: droppedRecordsPointer,
        get: (root) => root.droppedRecords,
        set: (root, value) => root.copyWith(droppedRecords: value as int),
      ),
      recordsPointer => ZorphyLens<ZfaIncidentBundle, Object?>(
        path: recordsPointer,
        get: (root) => root.records,
        set: (root, value) =>
            root.copyWith(records: value as List<ZfaFlightRecord>),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaIncidentBundleCopyWith {
  ZfaIncidentBundle call({
    String? schemaVersion,
    DateTime? createdAt,
    String? appVersion,
    Object? bootId = _sentinel,
    DateTime? clockEpoch,
    String? connectivity,
    Object? marketContext = _sentinel,
    Map<String, String>? storeRevisions,
    Object? failure = _sentinel,
    int? droppedRecords,
    List<ZfaFlightRecord>? records,
  });
}

final class _ZfaIncidentBundleCopyWith implements ZfaIncidentBundleCopyWith {
  const _ZfaIncidentBundleCopyWith(this._value);

  final ZfaIncidentBundle _value;

  @override
  ZfaIncidentBundle call({
    Object? schemaVersion,
    Object? createdAt,
    Object? appVersion,
    Object? bootId = _sentinel,
    Object? clockEpoch,
    Object? connectivity,
    Object? marketContext = _sentinel,
    Object? storeRevisions,
    Object? failure = _sentinel,
    Object? droppedRecords,
    Object? records,
  }) {
    _value;
    return ZfaIncidentBundle.fromTrusted(
      schemaVersion: schemaVersion == null
          ? _value.schemaVersion
          : schemaVersion as String,
      createdAt: createdAt == null ? _value.createdAt : createdAt as DateTime,
      appVersion: appVersion == null ? _value.appVersion : appVersion as String,
      bootId: _zorphyCopyWithIdentical(bootId, _sentinel)
          ? _value.bootId
          : bootId as String?,
      clockEpoch: clockEpoch == null
          ? _value.clockEpoch
          : clockEpoch as DateTime,
      connectivity: connectivity == null
          ? _value.connectivity
          : connectivity as String,
      marketContext: _zorphyCopyWithIdentical(marketContext, _sentinel)
          ? _value.marketContext
          : marketContext as ZfaMarketContext?,
      storeRevisions: storeRevisions == null
          ? _value.storeRevisions
          : storeRevisions as Map<String, String>,
      failure: _zorphyCopyWithIdentical(failure, _sentinel)
          ? _value.failure
          : failure as AppFailure?,
      droppedRecords: droppedRecords == null
          ? _value.droppedRecords
          : droppedRecords as int,
      records: records == null
          ? _value.records
          : records as List<ZfaFlightRecord>,
    );
  }
}

class ZfaIncidentBundleMockData {
  ZfaIncidentBundleMockData._();

  static ZfaIncidentBundle single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'ZfaIncidentBundleMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return ZfaIncidentBundle.fromTrusted(
      schemaVersion: 'schemaversion-${seed}',
      createdAt: DateTime.utc(2026, 1, 1).add(Duration(hours: seed + 299)),
      appVersion: 'appversion-${seed}',
      bootId: 'bootid-${seed}',
      clockEpoch: DateTime.utc(2026, 1, 1).add(Duration(hours: seed + 339)),
      connectivity: 'connectivity-${seed}',
      marketContext: ZfaMarketContextMockData.maybeSingle(
        seed: seed,
        depth: depth + 1,
      ),
      storeRevisions: {'storerevisions-${seed}': 'storerevisions-${seed}'},
      failure: AppFailureMockData.maybeSingle(seed: seed, depth: depth + 1),
      droppedRecords: seed % 97 + 842,
      records: [
        ?ZfaFlightRecordMockData.maybeSingle(seed: seed, depth: depth + 1),
      ],
    );
  }

  static ZfaIncidentBundle? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaIncidentBundle> list({int count = 10}) {
    return List<ZfaIncidentBundle>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaIncidentBundleWireFixtures {
  ZfaIncidentBundleWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaIncidentBundleMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('schemaVersion'));
    maps.add(Map<String, Object?>.of(base)..['schemaVersion'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('createdAt'));
    maps.add(Map<String, Object?>.of(base)..['createdAt'] = 'not-a-datetime');
    maps.add(Map<String, Object?>.of(base)..remove('appVersion'));
    maps.add(Map<String, Object?>.of(base)..['appVersion'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['bootId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('clockEpoch'));
    maps.add(Map<String, Object?>.of(base)..['clockEpoch'] = 'not-a-datetime');
    maps.add(Map<String, Object?>.of(base)..remove('connectivity'));
    maps.add(Map<String, Object?>.of(base)..['connectivity'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('storeRevisions'));
    maps.add(Map<String, Object?>.of(base)..['storeRevisions'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..remove('droppedRecords'));
    maps.add(Map<String, Object?>.of(base)..['droppedRecords'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('records'));
    maps.add(Map<String, Object?>.of(base)..['records'] = 'not-a-list');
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

DateTime? _boundaryDateTime(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) {
      return parsed;
    }
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'DateTime (ISO-8601 String)',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

/// Typed lenses over [ZfaIncidentBundle] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaIncidentBundle.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaIncidentBundleLenses {
  const ZfaIncidentBundleLenses();

  ZorphyLens<ZfaIncidentBundle, String> get schemaVersion =>
      const ZorphyLens<ZfaIncidentBundle, String>(
        path: ZfaIncidentBundle.schemaVersionPointer,
        get: _getSchemaVersion,
        set: _setSchemaVersion,
      );

  static String _getSchemaVersion(ZfaIncidentBundle root) => root.schemaVersion;

  static ZfaIncidentBundle _setSchemaVersion(
    ZfaIncidentBundle root,
    String value,
  ) => root.copyWith(schemaVersion: value);

  ZorphyLens<ZfaIncidentBundle, DateTime> get createdAt =>
      const ZorphyLens<ZfaIncidentBundle, DateTime>(
        path: ZfaIncidentBundle.createdAtPointer,
        get: _getCreatedAt,
        set: _setCreatedAt,
      );

  static DateTime _getCreatedAt(ZfaIncidentBundle root) => root.createdAt;

  static ZfaIncidentBundle _setCreatedAt(
    ZfaIncidentBundle root,
    DateTime value,
  ) => root.copyWith(createdAt: value);

  ZorphyLens<ZfaIncidentBundle, String> get appVersion =>
      const ZorphyLens<ZfaIncidentBundle, String>(
        path: ZfaIncidentBundle.appVersionPointer,
        get: _getAppVersion,
        set: _setAppVersion,
      );

  static String _getAppVersion(ZfaIncidentBundle root) => root.appVersion;

  static ZfaIncidentBundle _setAppVersion(
    ZfaIncidentBundle root,
    String value,
  ) => root.copyWith(appVersion: value);

  ZorphyLens<ZfaIncidentBundle, String?> get bootId =>
      const ZorphyLens<ZfaIncidentBundle, String?>(
        path: ZfaIncidentBundle.bootIdPointer,
        get: _getBootId,
        set: _setBootId,
      );

  static String? _getBootId(ZfaIncidentBundle root) => root.bootId;

  static ZfaIncidentBundle _setBootId(ZfaIncidentBundle root, String? value) =>
      root.copyWith(bootId: value);

  ZorphyLens<ZfaIncidentBundle, DateTime> get clockEpoch =>
      const ZorphyLens<ZfaIncidentBundle, DateTime>(
        path: ZfaIncidentBundle.clockEpochPointer,
        get: _getClockEpoch,
        set: _setClockEpoch,
      );

  static DateTime _getClockEpoch(ZfaIncidentBundle root) => root.clockEpoch;

  static ZfaIncidentBundle _setClockEpoch(
    ZfaIncidentBundle root,
    DateTime value,
  ) => root.copyWith(clockEpoch: value);

  ZorphyLens<ZfaIncidentBundle, String> get connectivity =>
      const ZorphyLens<ZfaIncidentBundle, String>(
        path: ZfaIncidentBundle.connectivityPointer,
        get: _getConnectivity,
        set: _setConnectivity,
      );

  static String _getConnectivity(ZfaIncidentBundle root) => root.connectivity;

  static ZfaIncidentBundle _setConnectivity(
    ZfaIncidentBundle root,
    String value,
  ) => root.copyWith(connectivity: value);

  ZorphyLens<ZfaIncidentBundle, ZfaMarketContext?> get marketContext =>
      const ZorphyLens<ZfaIncidentBundle, ZfaMarketContext?>(
        path: ZfaIncidentBundle.marketContextPointer,
        get: _getMarketContext,
        set: _setMarketContext,
      );

  static ZfaMarketContext? _getMarketContext(ZfaIncidentBundle root) =>
      root.marketContext;

  static ZfaIncidentBundle _setMarketContext(
    ZfaIncidentBundle root,
    ZfaMarketContext? value,
  ) => root.copyWith(marketContext: value);

  ZorphyLens<ZfaIncidentBundle, Map<String, String>> get storeRevisions =>
      const ZorphyLens<ZfaIncidentBundle, Map<String, String>>(
        path: ZfaIncidentBundle.storeRevisionsPointer,
        get: _getStoreRevisions,
        set: _setStoreRevisions,
      );

  static Map<String, String> _getStoreRevisions(ZfaIncidentBundle root) =>
      root.storeRevisions;

  static ZfaIncidentBundle _setStoreRevisions(
    ZfaIncidentBundle root,
    Map<String, String> value,
  ) => root.copyWith(storeRevisions: value);

  ZorphyLens<ZfaIncidentBundle, AppFailure?> get failure =>
      const ZorphyLens<ZfaIncidentBundle, AppFailure?>(
        path: ZfaIncidentBundle.failurePointer,
        get: _getFailure,
        set: _setFailure,
      );

  static AppFailure? _getFailure(ZfaIncidentBundle root) => root.failure;

  static ZfaIncidentBundle _setFailure(
    ZfaIncidentBundle root,
    AppFailure? value,
  ) => root.copyWith(failure: value);

  ZorphyLens<ZfaIncidentBundle, int> get droppedRecords =>
      const ZorphyLens<ZfaIncidentBundle, int>(
        path: ZfaIncidentBundle.droppedRecordsPointer,
        get: _getDroppedRecords,
        set: _setDroppedRecords,
      );

  static int _getDroppedRecords(ZfaIncidentBundle root) => root.droppedRecords;

  static ZfaIncidentBundle _setDroppedRecords(
    ZfaIncidentBundle root,
    int value,
  ) => root.copyWith(droppedRecords: value);

  ZorphyLens<ZfaIncidentBundle, List<ZfaFlightRecord>> get records =>
      const ZorphyLens<ZfaIncidentBundle, List<ZfaFlightRecord>>(
        path: ZfaIncidentBundle.recordsPointer,
        get: _getRecords,
        set: _setRecords,
      );

  static List<ZfaFlightRecord> _getRecords(ZfaIncidentBundle root) =>
      root.records;

  static ZfaIncidentBundle _setRecords(
    ZfaIncidentBundle root,
    List<ZfaFlightRecord> value,
  ) => root.copyWith(records: value);
}

/// Typed field descriptors over [ZfaIncidentBundle] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaIncidentBundleFields.all`.
abstract final class ZfaIncidentBundleFields {
  static const ZorphyField<ZfaIncidentBundle, String> schemaVersion =
      ZorphyField<ZfaIncidentBundle, String>(
        name: 'schemaVersion',
        jsonKey: 'schemaVersion',
        pointer: ZfaIncidentBundle.schemaVersionPointer,
        get: _getSchemaVersion,
        set: _setSchemaVersion,
      );

  static const ZorphyField<ZfaIncidentBundle, DateTime> createdAt =
      ZorphyField<ZfaIncidentBundle, DateTime>(
        name: 'createdAt',
        jsonKey: 'createdAt',
        pointer: ZfaIncidentBundle.createdAtPointer,
        get: _getCreatedAt,
        set: _setCreatedAt,
      );

  static const ZorphyField<ZfaIncidentBundle, String> appVersion =
      ZorphyField<ZfaIncidentBundle, String>(
        name: 'appVersion',
        jsonKey: 'appVersion',
        pointer: ZfaIncidentBundle.appVersionPointer,
        get: _getAppVersion,
        set: _setAppVersion,
      );

  static const ZorphyField<ZfaIncidentBundle, String?> bootId =
      ZorphyField<ZfaIncidentBundle, String?>(
        name: 'bootId',
        jsonKey: 'bootId',
        pointer: ZfaIncidentBundle.bootIdPointer,
        get: _getBootId,
        set: _setBootId,
      );

  static const ZorphyField<ZfaIncidentBundle, DateTime> clockEpoch =
      ZorphyField<ZfaIncidentBundle, DateTime>(
        name: 'clockEpoch',
        jsonKey: 'clockEpoch',
        pointer: ZfaIncidentBundle.clockEpochPointer,
        get: _getClockEpoch,
        set: _setClockEpoch,
      );

  static const ZorphyField<ZfaIncidentBundle, String> connectivity =
      ZorphyField<ZfaIncidentBundle, String>(
        name: 'connectivity',
        jsonKey: 'connectivity',
        pointer: ZfaIncidentBundle.connectivityPointer,
        get: _getConnectivity,
        set: _setConnectivity,
      );

  static const ZorphyField<ZfaIncidentBundle, ZfaMarketContext?> marketContext =
      ZorphyField<ZfaIncidentBundle, ZfaMarketContext?>(
        name: 'marketContext',
        jsonKey: 'marketContext',
        pointer: ZfaIncidentBundle.marketContextPointer,
        get: _getMarketContext,
        set: _setMarketContext,
      );

  static const ZorphyField<ZfaIncidentBundle, Map<String, String>>
  storeRevisions = ZorphyField<ZfaIncidentBundle, Map<String, String>>(
    name: 'storeRevisions',
    jsonKey: 'storeRevisions',
    pointer: ZfaIncidentBundle.storeRevisionsPointer,
    get: _getStoreRevisions,
    set: _setStoreRevisions,
  );

  static const ZorphyField<ZfaIncidentBundle, AppFailure?> failure =
      ZorphyField<ZfaIncidentBundle, AppFailure?>(
        name: 'failure',
        jsonKey: 'failure',
        pointer: ZfaIncidentBundle.failurePointer,
        get: _getFailure,
        set: _setFailure,
      );

  static const ZorphyField<ZfaIncidentBundle, int> droppedRecords =
      ZorphyField<ZfaIncidentBundle, int>(
        name: 'droppedRecords',
        jsonKey: 'droppedRecords',
        pointer: ZfaIncidentBundle.droppedRecordsPointer,
        get: _getDroppedRecords,
        set: _setDroppedRecords,
      );

  static const ZorphyField<ZfaIncidentBundle, List<ZfaFlightRecord>> records =
      ZorphyField<ZfaIncidentBundle, List<ZfaFlightRecord>>(
        name: 'records',
        jsonKey: 'records',
        pointer: ZfaIncidentBundle.recordsPointer,
        get: _getRecords,
        set: _setRecords,
      );

  static final List<ZorphyField<ZfaIncidentBundle, Object?>> all =
      List.unmodifiable([
        schemaVersion.asObject,
        createdAt.asObject,
        appVersion.asObject,
        bootId.asObject,
        clockEpoch.asObject,
        connectivity.asObject,
        marketContext.asObject,
        storeRevisions.asObject,
        failure.asObject,
        droppedRecords.asObject,
        records.asObject,
      ]);

  static String _getSchemaVersion(ZfaIncidentBundle root) => root.schemaVersion;

  static ZfaIncidentBundle _setSchemaVersion(
    ZfaIncidentBundle root,
    String value,
  ) => root.copyWith(schemaVersion: value);

  static DateTime _getCreatedAt(ZfaIncidentBundle root) => root.createdAt;

  static ZfaIncidentBundle _setCreatedAt(
    ZfaIncidentBundle root,
    DateTime value,
  ) => root.copyWith(createdAt: value);

  static String _getAppVersion(ZfaIncidentBundle root) => root.appVersion;

  static ZfaIncidentBundle _setAppVersion(
    ZfaIncidentBundle root,
    String value,
  ) => root.copyWith(appVersion: value);

  static String? _getBootId(ZfaIncidentBundle root) => root.bootId;

  static ZfaIncidentBundle _setBootId(ZfaIncidentBundle root, String? value) =>
      root.copyWith(bootId: value);

  static DateTime _getClockEpoch(ZfaIncidentBundle root) => root.clockEpoch;

  static ZfaIncidentBundle _setClockEpoch(
    ZfaIncidentBundle root,
    DateTime value,
  ) => root.copyWith(clockEpoch: value);

  static String _getConnectivity(ZfaIncidentBundle root) => root.connectivity;

  static ZfaIncidentBundle _setConnectivity(
    ZfaIncidentBundle root,
    String value,
  ) => root.copyWith(connectivity: value);

  static ZfaMarketContext? _getMarketContext(ZfaIncidentBundle root) =>
      root.marketContext;

  static ZfaIncidentBundle _setMarketContext(
    ZfaIncidentBundle root,
    ZfaMarketContext? value,
  ) => root.copyWith(marketContext: value);

  static Map<String, String> _getStoreRevisions(ZfaIncidentBundle root) =>
      root.storeRevisions;

  static ZfaIncidentBundle _setStoreRevisions(
    ZfaIncidentBundle root,
    Map<String, String> value,
  ) => root.copyWith(storeRevisions: value);

  static AppFailure? _getFailure(ZfaIncidentBundle root) => root.failure;

  static ZfaIncidentBundle _setFailure(
    ZfaIncidentBundle root,
    AppFailure? value,
  ) => root.copyWith(failure: value);

  static int _getDroppedRecords(ZfaIncidentBundle root) => root.droppedRecords;

  static ZfaIncidentBundle _setDroppedRecords(
    ZfaIncidentBundle root,
    int value,
  ) => root.copyWith(droppedRecords: value);

  static List<ZfaFlightRecord> _getRecords(ZfaIncidentBundle root) =>
      root.records;

  static ZfaIncidentBundle _setRecords(
    ZfaIncidentBundle root,
    List<ZfaFlightRecord> value,
  ) => root.copyWith(records: value);
}

/// The reflection-free value descriptor for [ZfaIncidentBundle] (arrrrny/zorphy#1167).
final class _ZfaIncidentBundleDescriptor
    implements ZorphyValueDescriptor<ZfaIncidentBundle> {
  const _ZfaIncidentBundleDescriptor._();

  static final List<ZorphyDescriptorField<ZfaIncidentBundle, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'schemaVersion',
      (entity) => entity.schemaVersion,
      (entity, value) => entity.copyWith(schemaVersion: value as String),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'createdAt',
      (entity) => entity.createdAt,
      (entity, value) => entity.copyWith(createdAt: value as DateTime),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'appVersion',
      (entity) => entity.appVersion,
      (entity, value) => entity.copyWith(appVersion: value as String),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'bootId',
      (entity) => entity.bootId,
      (entity, value) => entity.copyWith(bootId: value as String?),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'clockEpoch',
      (entity) => entity.clockEpoch,
      (entity, value) => entity.copyWith(clockEpoch: value as DateTime),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'connectivity',
      (entity) => entity.connectivity,
      (entity, value) => entity.copyWith(connectivity: value as String),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'marketContext',
      (entity) => entity.marketContext,
      (entity, value) =>
          entity.copyWith(marketContext: value as ZfaMarketContext?),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'storeRevisions',
      (entity) => entity.storeRevisions,
      (entity, value) =>
          entity.copyWith(storeRevisions: value as Map<String, String>),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'failure',
      (entity) => entity.failure,
      (entity, value) => entity.copyWith(failure: value as AppFailure?),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'droppedRecords',
      (entity) => entity.droppedRecords,
      (entity, value) => entity.copyWith(droppedRecords: value as int),
    )),
    (ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
      'records',
      (entity) => entity.records,
      (entity, value) =>
          entity.copyWith(records: value as List<ZfaFlightRecord>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaIncidentBundle.schemaVersionPointer,
    ZfaIncidentBundle.createdAtPointer,
    ZfaIncidentBundle.appVersionPointer,
    ZfaIncidentBundle.bootIdPointer,
    ZfaIncidentBundle.clockEpochPointer,
    ZfaIncidentBundle.connectivityPointer,
    ZfaIncidentBundle.marketContextPointer,
    ZfaIncidentBundle.storeRevisionsPointer,
    ZfaIncidentBundle.failurePointer,
    ZfaIncidentBundle.droppedRecordsPointer,
    ZfaIncidentBundle.recordsPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaIncidentBundle.schemaVersionPointer,
    ZfaIncidentBundle.createdAtPointer,
    ZfaIncidentBundle.appVersionPointer,
    ZfaIncidentBundle.bootIdPointer,
    ZfaIncidentBundle.clockEpochPointer,
    ZfaIncidentBundle.connectivityPointer,
    ZfaIncidentBundle.marketContextPointer,
    ZfaIncidentBundle.storeRevisionsPointer,
    ZfaIncidentBundle.failurePointer,
    ZfaIncidentBundle.droppedRecordsPointer,
    ZfaIncidentBundle.recordsPointer,
  ];

  String get typeName {
    return 'ZfaIncidentBundle';
  }

  List<ZorphyDescriptorField<ZfaIncidentBundle, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'schemaVersion',
        (entity) => entity.schemaVersion,
        (entity, value) => entity.copyWith(schemaVersion: value as String),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'createdAt',
        (entity) => entity.createdAt,
        (entity, value) => entity.copyWith(createdAt: value as DateTime),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'appVersion',
        (entity) => entity.appVersion,
        (entity, value) => entity.copyWith(appVersion: value as String),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'bootId',
        (entity) => entity.bootId,
        (entity, value) => entity.copyWith(bootId: value as String?),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'clockEpoch',
        (entity) => entity.clockEpoch,
        (entity, value) => entity.copyWith(clockEpoch: value as DateTime),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'connectivity',
        (entity) => entity.connectivity,
        (entity, value) => entity.copyWith(connectivity: value as String),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'marketContext',
        (entity) => entity.marketContext,
        (entity, value) =>
            entity.copyWith(marketContext: value as ZfaMarketContext?),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'storeRevisions',
        (entity) => entity.storeRevisions,
        (entity, value) =>
            entity.copyWith(storeRevisions: value as Map<String, String>),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'failure',
        (entity) => entity.failure,
        (entity, value) => entity.copyWith(failure: value as AppFailure?),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'droppedRecords',
        (entity) => entity.droppedRecords,
        (entity, value) => entity.copyWith(droppedRecords: value as int),
      ),
      ZorphyDescriptorField<ZfaIncidentBundle, Object?>(
        'records',
        (entity) => entity.records,
        (entity, value) =>
            entity.copyWith(records: value as List<ZfaFlightRecord>),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaIncidentBundle entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaIncidentBundle> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaIncidentBundle.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaIncidentBundle, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaIncidentBundle, Object?>?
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
