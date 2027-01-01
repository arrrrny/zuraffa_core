// dart format width=80
part of 'telemetry_record.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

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
    this.spanId,
    this.parentSpanId,
    this.durationMicros,
    this.status = TelemetryStatus.unset,
    this.metrics = const <String, double>{},
    this.kind = TelemetrySignalKind.event,
  });

  TelemetryRecord.fromTrusted({
    required this.name,
    required this.timestamp,
    required this.severity,
    Map<String, Object?> attributes = const <String, Object?>{},
    required this.traceId,
    this.spanId,
    this.parentSpanId,
    this.durationMicros,
    this.status = TelemetryStatus.unset,
    Map<String, double> metrics = const <String, double>{},
    this.kind = TelemetrySignalKind.event,
  }) : attributes = Map<String, Object?>.unmodifiable(attributes),
       metrics = Map<String, double>.unmodifiable(metrics);

  final String name;

  final DateTime timestamp;

  final TelemetrySeverity severity;

  final Map<String, Object?> attributes;

  final String traceId;

  final String? spanId;

  final String? parentSpanId;

  final int? durationMicros;

  final TelemetryStatus status;

  final Map<String, double> metrics;

  final TelemetrySignalKind kind;

  static const TelemetryRecordLenses lenses = TelemetryRecordLenses();

  static const ZorphyValueDescriptor<TelemetryRecord> descriptor =
      _TelemetryRecordDescriptor._();

  static const String namePointer = '/name';

  static const String timestampPointer = '/timestamp';

  static const String severityPointer = '/severity';

  static const String attributesPointer = '/attributes';

  static const String traceIdPointer = '/traceId';

  static const String spanIdPointer = '/spanId';

  static const String parentSpanIdPointer = '/parentSpanId';

  static const String durationMicrosPointer = '/durationMicros';

  static const String statusPointer = '/status';

  static const String metricsPointer = '/metrics';

  static const String kindPointer = '/kind';

  TelemetryRecordCopyWith get copyWith => _TelemetryRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TelemetryRecord &&
        this.name == other.name &&
        this.timestamp == other.timestamp &&
        this.severity == other.severity &&
        ZorphyCollections.equals(this.attributes, other.attributes) &&
        this.traceId == other.traceId &&
        this.spanId == other.spanId &&
        this.parentSpanId == other.parentSpanId &&
        this.durationMicros == other.durationMicros &&
        this.status == other.status &&
        ZorphyCollections.equals(this.metrics, other.metrics) &&
        this.kind == other.kind;
  }

  @override
  int get hashCode => Object.hashAll([
    name,
    timestamp,
    severity,
    ZorphyCollections.hash(attributes),
    traceId,
    spanId,
    parentSpanId,
    durationMicros,
    status,
    ZorphyCollections.hash(metrics),
    kind,
  ]);

  @override
  String toString() =>
      'TelemetryRecord(name: ${name}, timestamp: ${timestamp}, severity: ${severity}, attributes: ${attributes}, traceId: ${traceId}, spanId: ${spanId}, parentSpanId: ${parentSpanId}, durationMicros: ${durationMicros}, status: ${status}, metrics: ${metrics}, kind: ${kind})';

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
          'spanId',
          'parentSpanId',
          'durationMicros',
          'status',
          'metrics',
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
    final Object? raw_spanId = rawMap['spanId'];
    String? _spanId;
    if (raw_spanId != null) {
      _spanId = _boundaryAs<String>(raw_spanId, spanIdPointer, violations);
    }
    final Object? raw_parentSpanId = rawMap['parentSpanId'];
    String? _parentSpanId;
    if (raw_parentSpanId != null) {
      _parentSpanId = _boundaryAs<String>(
        raw_parentSpanId,
        parentSpanIdPointer,
        violations,
      );
    }
    final Object? raw_durationMicros = rawMap['durationMicros'];
    int? _durationMicros;
    if (raw_durationMicros != null) {
      _durationMicros = _boundaryAs<int>(
        raw_durationMicros,
        durationMicrosPointer,
        violations,
      );
    }
    final Object? raw_status = rawMap['status'];
    TelemetryStatus? _status;
    if (rawMap.containsKey('status')) {
      _status = ZorphyPatchWire.enumByName<TelemetryStatus>(
        TelemetryStatus.values,
        raw_status,
        statusPointer,
        violations,
      );
    }
    final Object? raw_metrics = rawMap['metrics'];
    Map<String, double>? _metrics;
    if (rawMap.containsKey('metrics')) {
      final map_metrics = _boundaryObject(
        raw_metrics,
        metricsPointer,
        violations,
      );
      if (map_metrics != null) {
        final decoded_metrics = <String, double>{};
        for (final entry in map_metrics.entries) {
          final path_metrics =
              metricsPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
          final element_metrics = _boundaryDouble(
            map_metrics[entry.key],
            path_metrics,
            violations,
          );
          if (element_metrics != null) {
            decoded_metrics[entry.key] = element_metrics;
          }
        }
        _metrics = decoded_metrics;
      }
    }
    final Object? raw_kind = rawMap['kind'];
    TelemetrySignalKind? _kind;
    if (rawMap.containsKey('kind')) {
      _kind = ZorphyPatchWire.enumByName<TelemetrySignalKind>(
        TelemetrySignalKind.values,
        raw_kind,
        kindPointer,
        violations,
      );
    }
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
        spanId: _spanId,
        parentSpanId: _parentSpanId,
        durationMicros: _durationMicros,
        status: rawMap.containsKey('status')
            ? _status!
            : _zorphyDefault_status(),
        metrics: rawMap.containsKey('metrics')
            ? _metrics!
            : _zorphyDefault_metrics(),
        kind: rawMap.containsKey('kind') ? _kind! : _zorphyDefault_kind(),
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
    map['severity'] = EnumName(this.severity).name;
    map['attributes'] = this.attributes;
    map['traceId'] = this.traceId;
    final _spanId = this.spanId;
    if (_spanId != null) {
      map['spanId'] = _spanId;
    }
    final _parentSpanId = this.parentSpanId;
    if (_parentSpanId != null) {
      map['parentSpanId'] = _parentSpanId;
    }
    final _durationMicros = this.durationMicros;
    if (_durationMicros != null) {
      map['durationMicros'] = _durationMicros;
    }
    map['status'] = EnumName(this.status).name;
    map['metrics'] = this.metrics;
    map['kind'] = EnumName(this.kind).name;
    return map;
  }

  static Map<String, Object?> _zorphyDefault_attributes() {
    return const <String, Object?>{};
  }

  static TelemetryStatus _zorphyDefault_status() {
    return TelemetryStatus.unset;
  }

  static Map<String, double> _zorphyDefault_metrics() {
    return const <String, double>{};
  }

  static TelemetrySignalKind _zorphyDefault_kind() {
    return TelemetrySignalKind.event;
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
      spanIdPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: spanIdPointer,
        get: (root) => root.spanId,
        set: (root, value) => root.copyWith(spanId: value as String?),
      ),
      parentSpanIdPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: parentSpanIdPointer,
        get: (root) => root.parentSpanId,
        set: (root, value) => root.copyWith(parentSpanId: value as String?),
      ),
      durationMicrosPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: durationMicrosPointer,
        get: (root) => root.durationMicros,
        set: (root, value) => root.copyWith(durationMicros: value as int?),
      ),
      statusPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: statusPointer,
        get: (root) => root.status,
        set: (root, value) => root.copyWith(status: value as TelemetryStatus),
      ),
      metricsPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: metricsPointer,
        get: (root) => root.metrics,
        set: (root, value) =>
            root.copyWith(metrics: value as Map<String, double>),
      ),
      kindPointer => ZorphyLens<TelemetryRecord, Object?>(
        path: kindPointer,
        get: (root) => root.kind,
        set: (root, value) => root.copyWith(kind: value as TelemetrySignalKind),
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
    Object? spanId = _sentinel,
    Object? parentSpanId = _sentinel,
    Object? durationMicros = _sentinel,
    TelemetryStatus? status,
    Map<String, double>? metrics,
    TelemetrySignalKind? kind,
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
    Object? spanId = _sentinel,
    Object? parentSpanId = _sentinel,
    Object? durationMicros = _sentinel,
    Object? status,
    Object? metrics,
    Object? kind,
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
      spanId: _zorphyCopyWithIdentical(spanId, _sentinel)
          ? _value.spanId
          : spanId as String?,
      parentSpanId: _zorphyCopyWithIdentical(parentSpanId, _sentinel)
          ? _value.parentSpanId
          : parentSpanId as String?,
      durationMicros: _zorphyCopyWithIdentical(durationMicros, _sentinel)
          ? _value.durationMicros
          : durationMicros as int?,
      status: status == null ? _value.status : status as TelemetryStatus,
      metrics: metrics == null
          ? _value.metrics
          : metrics as Map<String, double>,
      kind: kind == null ? _value.kind : kind as TelemetrySignalKind,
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
      spanId: 'spanid-${seed}',
      parentSpanId: 'parentspanid-${seed}',
      durationMicros: seed % 97 + 691,
      status: TelemetryStatus.values[seed % TelemetryStatus.values.length],
      metrics: {'metrics-${seed}': (seed % 97 + 179).toDouble() + 0.5},
      kind:
          TelemetrySignalKind.values[seed % TelemetrySignalKind.values.length],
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

class TelemetryRecordWireFixtures {
  TelemetryRecordWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return TelemetryRecordMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('name'));
    maps.add(Map<String, Object?>.of(base)..['name'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('timestamp'));
    maps.add(Map<String, Object?>.of(base)..['timestamp'] = 'not-a-datetime');
    maps.add(Map<String, Object?>.of(base)..remove('severity'));
    maps.add(Map<String, Object?>.of(base)..['attributes'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..remove('traceId'));
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['spanId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['parentSpanId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['durationMicros'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['metrics'] = 'not-a-map');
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

double? _boundaryDouble(
  Object? value,
  String path,
  List<FieldViolation> violations,
) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  violations.add(
    FieldViolation(
      path: path,
      expected: 'double',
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

  ZorphyLens<TelemetryRecord, String?> get spanId =>
      const ZorphyLens<TelemetryRecord, String?>(
        path: TelemetryRecord.spanIdPointer,
        get: _getSpanId,
        set: _setSpanId,
      );

  static String? _getSpanId(TelemetryRecord root) => root.spanId;

  static TelemetryRecord _setSpanId(TelemetryRecord root, String? value) =>
      root.copyWith(spanId: value);

  ZorphyLens<TelemetryRecord, String?> get parentSpanId =>
      const ZorphyLens<TelemetryRecord, String?>(
        path: TelemetryRecord.parentSpanIdPointer,
        get: _getParentSpanId,
        set: _setParentSpanId,
      );

  static String? _getParentSpanId(TelemetryRecord root) => root.parentSpanId;

  static TelemetryRecord _setParentSpanId(
    TelemetryRecord root,
    String? value,
  ) => root.copyWith(parentSpanId: value);

  ZorphyLens<TelemetryRecord, int?> get durationMicros =>
      const ZorphyLens<TelemetryRecord, int?>(
        path: TelemetryRecord.durationMicrosPointer,
        get: _getDurationMicros,
        set: _setDurationMicros,
      );

  static int? _getDurationMicros(TelemetryRecord root) => root.durationMicros;

  static TelemetryRecord _setDurationMicros(TelemetryRecord root, int? value) =>
      root.copyWith(durationMicros: value);

  ZorphyLens<TelemetryRecord, TelemetryStatus> get status =>
      const ZorphyLens<TelemetryRecord, TelemetryStatus>(
        path: TelemetryRecord.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static TelemetryStatus _getStatus(TelemetryRecord root) => root.status;

  static TelemetryRecord _setStatus(
    TelemetryRecord root,
    TelemetryStatus value,
  ) => root.copyWith(status: value);

  ZorphyLens<TelemetryRecord, Map<String, double>> get metrics =>
      const ZorphyLens<TelemetryRecord, Map<String, double>>(
        path: TelemetryRecord.metricsPointer,
        get: _getMetrics,
        set: _setMetrics,
      );

  static Map<String, double> _getMetrics(TelemetryRecord root) => root.metrics;

  static TelemetryRecord _setMetrics(
    TelemetryRecord root,
    Map<String, double> value,
  ) => root.copyWith(metrics: value);

  ZorphyLens<TelemetryRecord, TelemetrySignalKind> get kind =>
      const ZorphyLens<TelemetryRecord, TelemetrySignalKind>(
        path: TelemetryRecord.kindPointer,
        get: _getKind,
        set: _setKind,
      );

  static TelemetrySignalKind _getKind(TelemetryRecord root) => root.kind;

  static TelemetryRecord _setKind(
    TelemetryRecord root,
    TelemetrySignalKind value,
  ) => root.copyWith(kind: value);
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

  static const ZorphyField<TelemetryRecord, String?> spanId =
      ZorphyField<TelemetryRecord, String?>(
        name: 'spanId',
        jsonKey: 'spanId',
        pointer: TelemetryRecord.spanIdPointer,
        get: _getSpanId,
        set: _setSpanId,
      );

  static const ZorphyField<TelemetryRecord, String?> parentSpanId =
      ZorphyField<TelemetryRecord, String?>(
        name: 'parentSpanId',
        jsonKey: 'parentSpanId',
        pointer: TelemetryRecord.parentSpanIdPointer,
        get: _getParentSpanId,
        set: _setParentSpanId,
      );

  static const ZorphyField<TelemetryRecord, int?> durationMicros =
      ZorphyField<TelemetryRecord, int?>(
        name: 'durationMicros',
        jsonKey: 'durationMicros',
        pointer: TelemetryRecord.durationMicrosPointer,
        get: _getDurationMicros,
        set: _setDurationMicros,
      );

  static const ZorphyField<TelemetryRecord, TelemetryStatus> status =
      ZorphyField<TelemetryRecord, TelemetryStatus>(
        name: 'status',
        jsonKey: 'status',
        pointer: TelemetryRecord.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static const ZorphyField<TelemetryRecord, Map<String, double>> metrics =
      ZorphyField<TelemetryRecord, Map<String, double>>(
        name: 'metrics',
        jsonKey: 'metrics',
        pointer: TelemetryRecord.metricsPointer,
        get: _getMetrics,
        set: _setMetrics,
      );

  static const ZorphyField<TelemetryRecord, TelemetrySignalKind> kind =
      ZorphyField<TelemetryRecord, TelemetrySignalKind>(
        name: 'kind',
        jsonKey: 'kind',
        pointer: TelemetryRecord.kindPointer,
        get: _getKind,
        set: _setKind,
      );

  static final List<ZorphyField<TelemetryRecord, Object?>> all =
      List.unmodifiable([
        name.asObject,
        timestamp.asObject,
        severity.asObject,
        attributes.asObject,
        traceId.asObject,
        spanId.asObject,
        parentSpanId.asObject,
        durationMicros.asObject,
        status.asObject,
        metrics.asObject,
        kind.asObject,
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

  static String? _getSpanId(TelemetryRecord root) => root.spanId;

  static TelemetryRecord _setSpanId(TelemetryRecord root, String? value) =>
      root.copyWith(spanId: value);

  static String? _getParentSpanId(TelemetryRecord root) => root.parentSpanId;

  static TelemetryRecord _setParentSpanId(
    TelemetryRecord root,
    String? value,
  ) => root.copyWith(parentSpanId: value);

  static int? _getDurationMicros(TelemetryRecord root) => root.durationMicros;

  static TelemetryRecord _setDurationMicros(TelemetryRecord root, int? value) =>
      root.copyWith(durationMicros: value);

  static TelemetryStatus _getStatus(TelemetryRecord root) => root.status;

  static TelemetryRecord _setStatus(
    TelemetryRecord root,
    TelemetryStatus value,
  ) => root.copyWith(status: value);

  static Map<String, double> _getMetrics(TelemetryRecord root) => root.metrics;

  static TelemetryRecord _setMetrics(
    TelemetryRecord root,
    Map<String, double> value,
  ) => root.copyWith(metrics: value);

  static TelemetrySignalKind _getKind(TelemetryRecord root) => root.kind;

  static TelemetryRecord _setKind(
    TelemetryRecord root,
    TelemetrySignalKind value,
  ) => root.copyWith(kind: value);
}

/// The reflection-free value descriptor for [TelemetryRecord] (arrrrny/zorphy#1167).
final class _TelemetryRecordDescriptor
    implements ZorphyValueDescriptor<TelemetryRecord> {
  const _TelemetryRecordDescriptor._();

  static final List<ZorphyDescriptorField<TelemetryRecord, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'name',
      (entity) => entity.name,
      (entity, value) => entity.copyWith(name: value as String),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'timestamp',
      (entity) => entity.timestamp,
      (entity, value) => entity.copyWith(timestamp: value as DateTime),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'severity',
      (entity) => entity.severity,
      (entity, value) => entity.copyWith(severity: value as TelemetrySeverity),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'attributes',
      (entity) => entity.attributes,
      (entity, value) =>
          entity.copyWith(attributes: value as Map<String, Object?>),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'spanId',
      (entity) => entity.spanId,
      (entity, value) => entity.copyWith(spanId: value as String?),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'parentSpanId',
      (entity) => entity.parentSpanId,
      (entity, value) => entity.copyWith(parentSpanId: value as String?),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'durationMicros',
      (entity) => entity.durationMicros,
      (entity, value) => entity.copyWith(durationMicros: value as int?),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'status',
      (entity) => entity.status,
      (entity, value) => entity.copyWith(status: value as TelemetryStatus),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'metrics',
      (entity) => entity.metrics,
      (entity, value) => entity.copyWith(metrics: value as Map<String, double>),
    )),
    (ZorphyDescriptorField<TelemetryRecord, Object?>(
      'kind',
      (entity) => entity.kind,
      (entity, value) => entity.copyWith(kind: value as TelemetrySignalKind),
    )),
  ];

  static final List<String> _descriptorPointers = [
    TelemetryRecord.namePointer,
    TelemetryRecord.timestampPointer,
    TelemetryRecord.severityPointer,
    TelemetryRecord.attributesPointer,
    TelemetryRecord.traceIdPointer,
    TelemetryRecord.spanIdPointer,
    TelemetryRecord.parentSpanIdPointer,
    TelemetryRecord.durationMicrosPointer,
    TelemetryRecord.statusPointer,
    TelemetryRecord.metricsPointer,
    TelemetryRecord.kindPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    TelemetryRecord.namePointer,
    TelemetryRecord.timestampPointer,
    TelemetryRecord.severityPointer,
    TelemetryRecord.attributesPointer,
    TelemetryRecord.traceIdPointer,
    TelemetryRecord.spanIdPointer,
    TelemetryRecord.parentSpanIdPointer,
    TelemetryRecord.durationMicrosPointer,
    TelemetryRecord.statusPointer,
    TelemetryRecord.metricsPointer,
    TelemetryRecord.kindPointer,
  ];

  String get typeName {
    return 'TelemetryRecord';
  }

  List<ZorphyDescriptorField<TelemetryRecord, Object?>> get fields {
    return [
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'name',
        (entity) => entity.name,
        (entity, value) => entity.copyWith(name: value as String),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'timestamp',
        (entity) => entity.timestamp,
        (entity, value) => entity.copyWith(timestamp: value as DateTime),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'severity',
        (entity) => entity.severity,
        (entity, value) =>
            entity.copyWith(severity: value as TelemetrySeverity),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'attributes',
        (entity) => entity.attributes,
        (entity, value) =>
            entity.copyWith(attributes: value as Map<String, Object?>),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'spanId',
        (entity) => entity.spanId,
        (entity, value) => entity.copyWith(spanId: value as String?),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'parentSpanId',
        (entity) => entity.parentSpanId,
        (entity, value) => entity.copyWith(parentSpanId: value as String?),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'durationMicros',
        (entity) => entity.durationMicros,
        (entity, value) => entity.copyWith(durationMicros: value as int?),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'status',
        (entity) => entity.status,
        (entity, value) => entity.copyWith(status: value as TelemetryStatus),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'metrics',
        (entity) => entity.metrics,
        (entity, value) =>
            entity.copyWith(metrics: value as Map<String, double>),
      ),
      ZorphyDescriptorField<TelemetryRecord, Object?>(
        'kind',
        (entity) => entity.kind,
        (entity, value) => entity.copyWith(kind: value as TelemetrySignalKind),
      ),
    ];
  }

  Map<String, Object?> toWire(TelemetryRecord entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<TelemetryRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return TelemetryRecord.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<TelemetryRecord, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<TelemetryRecord, Object?>? _descriptorByPointer(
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
