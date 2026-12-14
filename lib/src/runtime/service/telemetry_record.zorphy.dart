// dart format width=80
part of 'telemetry_record.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class TelemetryRecord
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const TelemetryRecord({
    required this.name,
    required this.timestamp,
    required this.severity,
    this.attributes = const <String, Object?>{},
    required this.traceId,
  });

  TelemetryRecord.fromTrusted({
    required this.name,
    required this.timestamp,
    required this.severity,
    Map<String, Object?> attributes = const <String, Object?>{},
    required this.traceId,
  }) : attributes = Map<String, Object?>.unmodifiable(attributes);

  final String name;

  final DateTime timestamp;

  final TelemetrySeverity severity;

  final Map<String, Object?> attributes;

  final String traceId;

  static const TelemetryRecordLenses lenses = TelemetryRecordLenses();

  static const String namePointer = '/name';

  static const String timestampPointer = '/timestamp';

  static const String severityPointer = '/severity';

  static const String attributesPointer = '/attributes';

  static const String traceIdPointer = '/traceId';

  TelemetryRecordCopyWith get copyWith => _TelemetryRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TelemetryRecord &&
        this.name == other.name &&
        this.timestamp == other.timestamp &&
        this.severity == other.severity &&
        ZorphyCollections.equals(this.attributes, other.attributes) &&
        this.traceId == other.traceId;
  }

  @override
  int get hashCode => Object.hashAll([
    name,
    timestamp,
    severity,
    ZorphyCollections.hash(attributes),
    traceId,
  ]);

  @override
  String toString() =>
      'TelemetryRecord(name: ${name}, timestamp: ${timestamp}, severity: ${severity}, attributes: ${attributes}, traceId: ${traceId})';

  static ZorphyBoundaryResult<TelemetryRecord> fromWire(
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
      return BoundaryErr<TelemetryRecord>(
        targetType: 'TelemetryRecord',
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
          'name',
          'timestamp',
          'severity',
          'attributes',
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
    final Object? raw_name = rawMap['name'];
    final String? _name = _boundaryAs<String>(
      raw_name,
      namePointer,
      violations,
    );
    final Object? raw_timestamp = rawMap['timestamp'];
    final DateTime? _timestamp = _boundaryDateTime(
      raw_timestamp,
      timestampPointer,
      violations,
    );
    final Object? raw_severity = rawMap['severity'];
    final TelemetrySeverity? _severity =
        ZorphyPatchWire.enumByName<TelemetrySeverity>(
          TelemetrySeverity.values,
          raw_severity,
          severityPointer,
          violations,
        );
    final Object? raw_attributes = rawMap['attributes'];
    Map<String, Object?>? _attributes;
    if (rawMap.containsKey('attributes')) {
      final map_attributes = _boundaryObject(
        raw_attributes,
        attributesPointer,
        violations,
      );
      if (map_attributes != null) {
        final decoded_attributes = <String, Object?>{};
        for (final entry in map_attributes.entries) {
          final path_attributes =
              attributesPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
          if (map_attributes[entry.key] == null) {
            decoded_attributes[entry.key] = null;
          } else {
            final element_attributes = _boundaryAs<Object?>(
              map_attributes[entry.key],
              path_attributes,
              violations,
            );
            if (element_attributes != null) {
              decoded_attributes[entry.key] = element_attributes;
            }
          }
        }
        _attributes = decoded_attributes;
      }
    }
    final Object? raw_traceId = rawMap['traceId'];
    final String? _traceId = _boundaryAs<String>(
      raw_traceId,
      traceIdPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<TelemetryRecord>(
        targetType: 'TelemetryRecord',
        violations: violations,
      );
    }
    return BoundaryOk<TelemetryRecord>(
      TelemetryRecord.fromTrusted(
        name: _name!,
        timestamp: _timestamp!,
        severity: _severity!,
        attributes: rawMap.containsKey('attributes')
            ? _attributes!
            : _zorphyDefault_attributes(),
        traceId: _traceId!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding TelemetryRecord',
      );
    }
    final map = <String, Object?>{};
    map['name'] = this.name;
    map['timestamp'] = this.timestamp.toIso8601String();
    map['severity'] = this.severity.name;
    map['attributes'] = this.attributes;
    map['traceId'] = this.traceId;
    return map;
  }

  static Map<String, Object?> _zorphyDefault_attributes() {
    return const <String, Object?>{};
  }

  static ZorphyBoundaryResult<TelemetryRecord> fromJson(
    Map<String, dynamic> json,
  ) {
    return TelemetryRecord.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [TelemetryRecord].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<TelemetryRecord, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      namePointer => ZorphyLens<TelemetryRecord, Object?>(
        path: namePointer,
        get: (root) => root.name,
        set: (root, value) => root.copyWith(name: value as String),
      ),
      timestampPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: timestampPointer,
        get: (root) => root.timestamp,
        set: (root, value) => root.copyWith(timestamp: value as DateTime),
      ),
      severityPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: severityPointer,
        get: (root) => root.severity,
        set: (root, value) =>
            root.copyWith(severity: value as TelemetrySeverity),
      ),
      attributesPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: attributesPointer,
        get: (root) => root.attributes,
        set: (root, value) =>
            root.copyWith(attributes: value as Map<String, Object?>),
      ),
      traceIdPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class TelemetryRecordCopyWith {
  TelemetryRecord call({
    String? name,
    DateTime? timestamp,
    TelemetrySeverity? severity,
    Map<String, Object?>? attributes,
    String? traceId,
  });
}

final class _TelemetryRecordCopyWith implements TelemetryRecordCopyWith {
  const _TelemetryRecordCopyWith(this._value);

  final TelemetryRecord _value;

  @override
  TelemetryRecord call({
    Object? name,
    Object? timestamp,
    Object? severity,
    Object? attributes,
    Object? traceId,
  }) {
    _value;
    return TelemetryRecord.fromTrusted(
      name: name == null ? _value.name : name as String,
      timestamp: timestamp == null ? _value.timestamp : timestamp as DateTime,
      severity: severity == null
          ? _value.severity
          : severity as TelemetrySeverity,
      attributes: attributes == null
          ? _value.attributes
          : attributes as Map<String, Object?>,
      traceId: traceId == null ? _value.traceId : traceId as String,
    );
  }
}

class TelemetryRecordMockData {
  TelemetryRecordMockData._();

  static TelemetryRecord single({int seed = 0, int depth = 0}) {
    return TelemetryRecord.fromTrusted(
      name: 'name-${seed}',
      timestamp: DateTime.utc(2026, 1, 1).add(Duration(hours: seed + 670)),
      severity:
          TelemetrySeverity.values[seed % TelemetrySeverity.values.length],
      attributes: {},
      traceId: 'traceid-${seed}',
    );
  }

  static TelemetryRecord? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<TelemetryRecord> list({int count = 10}) {
    return List<TelemetryRecord>.generate(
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

DateTime? _boundaryDateTime(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is DateTime) return value;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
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

/// Typed lenses over [TelemetryRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `TelemetryRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class TelemetryRecordLenses {
  const TelemetryRecordLenses();

  ZorphyLens<TelemetryRecord, String> get name =>
      const ZorphyLens<TelemetryRecord, String>(
        path: TelemetryRecord.namePointer,
        get: _getName,
        set: _setName,
      );

  static String _getName(TelemetryRecord root) => root.name;

  static TelemetryRecord _setName(TelemetryRecord root, String value) =>
      root.copyWith(name: value);

  ZorphyLens<TelemetryRecord, DateTime> get timestamp =>
      const ZorphyLens<TelemetryRecord, DateTime>(
        path: TelemetryRecord.timestampPointer,
        get: _getTimestamp,
        set: _setTimestamp,
      );

  static DateTime _getTimestamp(TelemetryRecord root) => root.timestamp;

  static TelemetryRecord _setTimestamp(TelemetryRecord root, DateTime value) =>
      root.copyWith(timestamp: value);

  ZorphyLens<TelemetryRecord, TelemetrySeverity> get severity =>
      const ZorphyLens<TelemetryRecord, TelemetrySeverity>(
        path: TelemetryRecord.severityPointer,
        get: _getSeverity,
        set: _setSeverity,
      );

  static TelemetrySeverity _getSeverity(TelemetryRecord root) => root.severity;

  static TelemetryRecord _setSeverity(
    TelemetryRecord root,
    TelemetrySeverity value,
  ) => root.copyWith(severity: value);

  ZorphyLens<TelemetryRecord, Map<String, Object?>> get attributes =>
      const ZorphyLens<TelemetryRecord, Map<String, Object?>>(
        path: TelemetryRecord.attributesPointer,
        get: _getAttributes,
        set: _setAttributes,
      );

  static Map<String, Object?> _getAttributes(TelemetryRecord root) =>
      root.attributes;

  static TelemetryRecord _setAttributes(
    TelemetryRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(attributes: value);

  ZorphyLens<TelemetryRecord, String> get traceId =>
      const ZorphyLens<TelemetryRecord, String>(
        path: TelemetryRecord.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String _getTraceId(TelemetryRecord root) => root.traceId;

  static TelemetryRecord _setTraceId(TelemetryRecord root, String value) =>
      root.copyWith(traceId: value);
}

/// Typed field descriptors over [TelemetryRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `TelemetryRecordFields.all`.
abstract final class TelemetryRecordFields {
  static const ZorphyField<TelemetryRecord, String> name =
      ZorphyField<TelemetryRecord, String>(
        name: 'name',
        jsonKey: 'name',
        pointer: TelemetryRecord.namePointer,
        get: _getName,
        set: _setName,
      );

  static const ZorphyField<TelemetryRecord, DateTime> timestamp =
      ZorphyField<TelemetryRecord, DateTime>(
        name: 'timestamp',
        jsonKey: 'timestamp',
        pointer: TelemetryRecord.timestampPointer,
        get: _getTimestamp,
        set: _setTimestamp,
      );

  static const ZorphyField<TelemetryRecord, TelemetrySeverity> severity =
      ZorphyField<TelemetryRecord, TelemetrySeverity>(
        name: 'severity',
        jsonKey: 'severity',
        pointer: TelemetryRecord.severityPointer,
        get: _getSeverity,
        set: _setSeverity,
      );

  static const ZorphyField<TelemetryRecord, Map<String, Object?>> attributes =
      ZorphyField<TelemetryRecord, Map<String, Object?>>(
        name: 'attributes',
        jsonKey: 'attributes',
        pointer: TelemetryRecord.attributesPointer,
        get: _getAttributes,
        set: _setAttributes,
      );

  static const ZorphyField<TelemetryRecord, String> traceId =
      ZorphyField<TelemetryRecord, String>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: TelemetryRecord.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static final List<ZorphyField<TelemetryRecord, Object?>> all =
      List.unmodifiable([
        name.asObject,
        timestamp.asObject,
        severity.asObject,
        attributes.asObject,
        traceId.asObject,
      ]);

  static String _getName(TelemetryRecord root) => root.name;

  static TelemetryRecord _setName(TelemetryRecord root, String value) =>
      root.copyWith(name: value);

  static DateTime _getTimestamp(TelemetryRecord root) => root.timestamp;

  static TelemetryRecord _setTimestamp(TelemetryRecord root, DateTime value) =>
      root.copyWith(timestamp: value);

  static TelemetrySeverity _getSeverity(TelemetryRecord root) => root.severity;

  static TelemetryRecord _setSeverity(
    TelemetryRecord root,
    TelemetrySeverity value,
  ) => root.copyWith(severity: value);

  static Map<String, Object?> _getAttributes(TelemetryRecord root) =>
      root.attributes;

  static TelemetryRecord _setAttributes(
    TelemetryRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(attributes: value);

  static String _getTraceId(TelemetryRecord root) => root.traceId;

  static TelemetryRecord _setTraceId(TelemetryRecord root, String value) =>
      root.copyWith(traceId: value);
}
