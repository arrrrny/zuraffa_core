// dart format width=80
part of 'zfa_flight_record.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaFlightRecord
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaFlightRecord({
    required this.sequence,
    required this.kind,
    required this.timestamp,
    required this.traceId,
    this.spanId,
    required this.name,
    required this.data,
  });

  ZfaFlightRecord.fromTrusted({
    required this.sequence,
    required this.kind,
    required this.timestamp,
    required this.traceId,
    this.spanId,
    required this.name,
    required Map<String, Object?> data,
  }) : data = Map<String, Object?>.unmodifiable(data);

  final int sequence;

  final ZfaFlightRecordKind kind;

  final DateTime timestamp;

  final String traceId;

  final String? spanId;

  final String name;

  final Map<String, Object?> data;

  static const ZfaFlightRecordLenses lenses = ZfaFlightRecordLenses();

  static const ZorphyValueDescriptor<ZfaFlightRecord> descriptor =
      _ZfaFlightRecordDescriptor._();

  static const String sequencePointer = '/sequence';

  static const String kindPointer = '/kind';

  static const String timestampPointer = '/timestamp';

  static const String traceIdPointer = '/traceId';

  static const String spanIdPointer = '/spanId';

  static const String namePointer = '/name';

  static const String dataPointer = '/data';

  ZfaFlightRecordCopyWith get copyWith => _ZfaFlightRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaFlightRecord &&
        this.sequence == other.sequence &&
        this.kind == other.kind &&
        this.timestamp == other.timestamp &&
        this.traceId == other.traceId &&
        this.spanId == other.spanId &&
        this.name == other.name &&
        ZorphyCollections.equals(this.data, other.data);
  }

  @override
  int get hashCode => Object.hashAll([
    sequence,
    kind,
    timestamp,
    traceId,
    spanId,
    name,
    ZorphyCollections.hash(data),
  ]);

  @override
  String toString() =>
      'ZfaFlightRecord(sequence: ${sequence}, kind: ${kind}, timestamp: ${timestamp}, traceId: ${traceId}, spanId: ${spanId}, name: ${name}, data: ${data})';

  static ZorphyBoundaryResult<ZfaFlightRecord> fromWire(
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
      return BoundaryErr<ZfaFlightRecord>(
        targetType: 'ZfaFlightRecord',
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
          'sequence',
          'kind',
          'timestamp',
          'traceId',
          'spanId',
          'name',
          'data',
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
    final Object? raw_sequence = rawMap['sequence'];
    final int? _sequence = _boundaryAs<int>(
      raw_sequence,
      sequencePointer,
      violations,
    );
    final Object? raw_kind = rawMap['kind'];
    final ZfaFlightRecordKind? _kind =
        ZorphyPatchWire.enumByName<ZfaFlightRecordKind>(
          ZfaFlightRecordKind.values,
          raw_kind,
          kindPointer,
          violations,
        );
    final Object? raw_timestamp = rawMap['timestamp'];
    final DateTime? _timestamp = _boundaryDateTime(
      raw_timestamp,
      timestampPointer,
      violations,
    );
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
    final Object? raw_name = rawMap['name'];
    final String? _name = _boundaryAs<String>(
      raw_name,
      namePointer,
      violations,
    );
    final Object? raw_data = rawMap['data'];
    Map<String, Object?>? _data;
    final map_data = _boundaryObject(raw_data, dataPointer, violations);
    if (map_data != null) {
      final decoded_data = <String, Object?>{};
      for (final entry in map_data.entries) {
        final path_data =
            dataPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_data[entry.key] == null) {
          decoded_data[entry.key] = null;
        } else {
          final element_data = _boundaryAs<Object?>(
            map_data[entry.key],
            path_data,
            violations,
          );
          if (element_data != null) {
            decoded_data[entry.key] = element_data;
          }
        }
      }
      _data = decoded_data;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaFlightRecord>(
        targetType: 'ZfaFlightRecord',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaFlightRecord>(
      ZfaFlightRecord.fromTrusted(
        sequence: _sequence!,
        kind: _kind!,
        timestamp: _timestamp!,
        traceId: _traceId!,
        spanId: _spanId,
        name: _name!,
        data: _data!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaFlightRecord',
      );
    }
    final map = <String, Object?>{};
    map['sequence'] = this.sequence;
    map['kind'] = EnumName(this.kind).name;
    map['timestamp'] = this.timestamp.toIso8601String();
    map['traceId'] = this.traceId;
    final _spanId = this.spanId;
    if (_spanId != null) {
      map['spanId'] = _spanId;
    }
    map['name'] = this.name;
    map['data'] = this.data;
    return map;
  }

  static ZorphyBoundaryResult<ZfaFlightRecord> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaFlightRecord.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaFlightRecord].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaFlightRecord, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      sequencePointer => ZorphyLens<ZfaFlightRecord, Object?>(
        path: sequencePointer,
        get: (root) => root.sequence,
        set: (root, value) => root.copyWith(sequence: value as int),
      ),
      kindPointer => ZorphyLens<ZfaFlightRecord, Object?>(
        path: kindPointer,
        get: (root) => root.kind,
        set: (root, value) => root.copyWith(kind: value as ZfaFlightRecordKind),
      ),
      timestampPointer => ZorphyLens<ZfaFlightRecord, Object?>(
        path: timestampPointer,
        get: (root) => root.timestamp,
        set: (root, value) => root.copyWith(timestamp: value as DateTime),
      ),
      traceIdPointer => ZorphyLens<ZfaFlightRecord, Object?>(
        path: traceIdPointer,
        get: (root) => root.traceId,
        set: (root, value) => root.copyWith(traceId: value as String),
      ),
      spanIdPointer => ZorphyLens<ZfaFlightRecord, Object?>(
        path: spanIdPointer,
        get: (root) => root.spanId,
        set: (root, value) => root.copyWith(spanId: value as String?),
      ),
      namePointer => ZorphyLens<ZfaFlightRecord, Object?>(
        path: namePointer,
        get: (root) => root.name,
        set: (root, value) => root.copyWith(name: value as String),
      ),
      dataPointer => ZorphyLens<ZfaFlightRecord, Object?>(
        path: dataPointer,
        get: (root) => root.data,
        set: (root, value) =>
            root.copyWith(data: value as Map<String, Object?>),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaFlightRecordCopyWith {
  ZfaFlightRecord call({
    int? sequence,
    ZfaFlightRecordKind? kind,
    DateTime? timestamp,
    String? traceId,
    Object? spanId = _sentinel,
    String? name,
    Map<String, Object?>? data,
  });
}

final class _ZfaFlightRecordCopyWith implements ZfaFlightRecordCopyWith {
  const _ZfaFlightRecordCopyWith(this._value);

  final ZfaFlightRecord _value;

  @override
  ZfaFlightRecord call({
    Object? sequence,
    Object? kind,
    Object? timestamp,
    Object? traceId,
    Object? spanId = _sentinel,
    Object? name,
    Object? data,
  }) {
    _value;
    return ZfaFlightRecord.fromTrusted(
      sequence: sequence == null ? _value.sequence : sequence as int,
      kind: kind == null ? _value.kind : kind as ZfaFlightRecordKind,
      timestamp: timestamp == null ? _value.timestamp : timestamp as DateTime,
      traceId: traceId == null ? _value.traceId : traceId as String,
      spanId: _zorphyCopyWithIdentical(spanId, _sentinel)
          ? _value.spanId
          : spanId as String?,
      name: name == null ? _value.name : name as String,
      data: data == null ? _value.data : data as Map<String, Object?>,
    );
  }
}

class ZfaFlightRecordMockData {
  ZfaFlightRecordMockData._();

  static ZfaFlightRecord single({int seed = 0, int depth = 0}) {
    return ZfaFlightRecord.fromTrusted(
      sequence: seed % 97 + 337,
      kind:
          ZfaFlightRecordKind.values[seed % ZfaFlightRecordKind.values.length],
      timestamp: DateTime.utc(2026, 1, 1).add(Duration(hours: seed + 670)),
      traceId: 'traceid-${seed}',
      spanId: 'spanid-${seed}',
      name: 'name-${seed}',
      data: {},
    );
  }

  static ZfaFlightRecord? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaFlightRecord> list({int count = 10}) {
    return List<ZfaFlightRecord>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaFlightRecordWireFixtures {
  ZfaFlightRecordWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaFlightRecordMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sequence'));
    maps.add(Map<String, Object?>.of(base)..['sequence'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('kind'));
    maps.add(Map<String, Object?>.of(base)..remove('timestamp'));
    maps.add(Map<String, Object?>.of(base)..['timestamp'] = 'not-a-datetime');
    maps.add(Map<String, Object?>.of(base)..remove('traceId'));
    maps.add(Map<String, Object?>.of(base)..['traceId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['spanId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('name'));
    maps.add(Map<String, Object?>.of(base)..['name'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('data'));
    maps.add(Map<String, Object?>.of(base)..['data'] = 'not-a-map');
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

/// Typed lenses over [ZfaFlightRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaFlightRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaFlightRecordLenses {
  const ZfaFlightRecordLenses();

  ZorphyLens<ZfaFlightRecord, int> get sequence =>
      const ZorphyLens<ZfaFlightRecord, int>(
        path: ZfaFlightRecord.sequencePointer,
        get: _getSequence,
        set: _setSequence,
      );

  static int _getSequence(ZfaFlightRecord root) => root.sequence;

  static ZfaFlightRecord _setSequence(ZfaFlightRecord root, int value) =>
      root.copyWith(sequence: value);

  ZorphyLens<ZfaFlightRecord, ZfaFlightRecordKind> get kind =>
      const ZorphyLens<ZfaFlightRecord, ZfaFlightRecordKind>(
        path: ZfaFlightRecord.kindPointer,
        get: _getKind,
        set: _setKind,
      );

  static ZfaFlightRecordKind _getKind(ZfaFlightRecord root) => root.kind;

  static ZfaFlightRecord _setKind(
    ZfaFlightRecord root,
    ZfaFlightRecordKind value,
  ) => root.copyWith(kind: value);

  ZorphyLens<ZfaFlightRecord, DateTime> get timestamp =>
      const ZorphyLens<ZfaFlightRecord, DateTime>(
        path: ZfaFlightRecord.timestampPointer,
        get: _getTimestamp,
        set: _setTimestamp,
      );

  static DateTime _getTimestamp(ZfaFlightRecord root) => root.timestamp;

  static ZfaFlightRecord _setTimestamp(ZfaFlightRecord root, DateTime value) =>
      root.copyWith(timestamp: value);

  ZorphyLens<ZfaFlightRecord, String> get traceId =>
      const ZorphyLens<ZfaFlightRecord, String>(
        path: ZfaFlightRecord.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static String _getTraceId(ZfaFlightRecord root) => root.traceId;

  static ZfaFlightRecord _setTraceId(ZfaFlightRecord root, String value) =>
      root.copyWith(traceId: value);

  ZorphyLens<ZfaFlightRecord, String?> get spanId =>
      const ZorphyLens<ZfaFlightRecord, String?>(
        path: ZfaFlightRecord.spanIdPointer,
        get: _getSpanId,
        set: _setSpanId,
      );

  static String? _getSpanId(ZfaFlightRecord root) => root.spanId;

  static ZfaFlightRecord _setSpanId(ZfaFlightRecord root, String? value) =>
      root.copyWith(spanId: value);

  ZorphyLens<ZfaFlightRecord, String> get name =>
      const ZorphyLens<ZfaFlightRecord, String>(
        path: ZfaFlightRecord.namePointer,
        get: _getName,
        set: _setName,
      );

  static String _getName(ZfaFlightRecord root) => root.name;

  static ZfaFlightRecord _setName(ZfaFlightRecord root, String value) =>
      root.copyWith(name: value);

  ZorphyLens<ZfaFlightRecord, Map<String, Object?>> get data =>
      const ZorphyLens<ZfaFlightRecord, Map<String, Object?>>(
        path: ZfaFlightRecord.dataPointer,
        get: _getData,
        set: _setData,
      );

  static Map<String, Object?> _getData(ZfaFlightRecord root) => root.data;

  static ZfaFlightRecord _setData(
    ZfaFlightRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(data: value);
}

/// Typed field descriptors over [ZfaFlightRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaFlightRecordFields.all`.
abstract final class ZfaFlightRecordFields {
  static const ZorphyField<ZfaFlightRecord, int> sequence =
      ZorphyField<ZfaFlightRecord, int>(
        name: 'sequence',
        jsonKey: 'sequence',
        pointer: ZfaFlightRecord.sequencePointer,
        get: _getSequence,
        set: _setSequence,
      );

  static const ZorphyField<ZfaFlightRecord, ZfaFlightRecordKind> kind =
      ZorphyField<ZfaFlightRecord, ZfaFlightRecordKind>(
        name: 'kind',
        jsonKey: 'kind',
        pointer: ZfaFlightRecord.kindPointer,
        get: _getKind,
        set: _setKind,
      );

  static const ZorphyField<ZfaFlightRecord, DateTime> timestamp =
      ZorphyField<ZfaFlightRecord, DateTime>(
        name: 'timestamp',
        jsonKey: 'timestamp',
        pointer: ZfaFlightRecord.timestampPointer,
        get: _getTimestamp,
        set: _setTimestamp,
      );

  static const ZorphyField<ZfaFlightRecord, String> traceId =
      ZorphyField<ZfaFlightRecord, String>(
        name: 'traceId',
        jsonKey: 'traceId',
        pointer: ZfaFlightRecord.traceIdPointer,
        get: _getTraceId,
        set: _setTraceId,
      );

  static const ZorphyField<ZfaFlightRecord, String?> spanId =
      ZorphyField<ZfaFlightRecord, String?>(
        name: 'spanId',
        jsonKey: 'spanId',
        pointer: ZfaFlightRecord.spanIdPointer,
        get: _getSpanId,
        set: _setSpanId,
      );

  static const ZorphyField<ZfaFlightRecord, String> name =
      ZorphyField<ZfaFlightRecord, String>(
        name: 'name',
        jsonKey: 'name',
        pointer: ZfaFlightRecord.namePointer,
        get: _getName,
        set: _setName,
      );

  static const ZorphyField<ZfaFlightRecord, Map<String, Object?>> data =
      ZorphyField<ZfaFlightRecord, Map<String, Object?>>(
        name: 'data',
        jsonKey: 'data',
        pointer: ZfaFlightRecord.dataPointer,
        get: _getData,
        set: _setData,
      );

  static final List<ZorphyField<ZfaFlightRecord, Object?>> all =
      List.unmodifiable([
        sequence.asObject,
        kind.asObject,
        timestamp.asObject,
        traceId.asObject,
        spanId.asObject,
        name.asObject,
        data.asObject,
      ]);

  static int _getSequence(ZfaFlightRecord root) => root.sequence;

  static ZfaFlightRecord _setSequence(ZfaFlightRecord root, int value) =>
      root.copyWith(sequence: value);

  static ZfaFlightRecordKind _getKind(ZfaFlightRecord root) => root.kind;

  static ZfaFlightRecord _setKind(
    ZfaFlightRecord root,
    ZfaFlightRecordKind value,
  ) => root.copyWith(kind: value);

  static DateTime _getTimestamp(ZfaFlightRecord root) => root.timestamp;

  static ZfaFlightRecord _setTimestamp(ZfaFlightRecord root, DateTime value) =>
      root.copyWith(timestamp: value);

  static String _getTraceId(ZfaFlightRecord root) => root.traceId;

  static ZfaFlightRecord _setTraceId(ZfaFlightRecord root, String value) =>
      root.copyWith(traceId: value);

  static String? _getSpanId(ZfaFlightRecord root) => root.spanId;

  static ZfaFlightRecord _setSpanId(ZfaFlightRecord root, String? value) =>
      root.copyWith(spanId: value);

  static String _getName(ZfaFlightRecord root) => root.name;

  static ZfaFlightRecord _setName(ZfaFlightRecord root, String value) =>
      root.copyWith(name: value);

  static Map<String, Object?> _getData(ZfaFlightRecord root) => root.data;

  static ZfaFlightRecord _setData(
    ZfaFlightRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(data: value);
}

/// The reflection-free value descriptor for [ZfaFlightRecord] (arrrrny/zorphy#1167).
final class _ZfaFlightRecordDescriptor
    implements ZorphyValueDescriptor<ZfaFlightRecord> {
  const _ZfaFlightRecordDescriptor._();

  static final List<ZorphyDescriptorField<ZfaFlightRecord, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaFlightRecord, Object?>(
      'sequence',
      (entity) => entity.sequence,
      (entity, value) => entity.copyWith(sequence: value as int),
    )),
    (ZorphyDescriptorField<ZfaFlightRecord, Object?>(
      'kind',
      (entity) => entity.kind,
      (entity, value) => entity.copyWith(kind: value as ZfaFlightRecordKind),
    )),
    (ZorphyDescriptorField<ZfaFlightRecord, Object?>(
      'timestamp',
      (entity) => entity.timestamp,
      (entity, value) => entity.copyWith(timestamp: value as DateTime),
    )),
    (ZorphyDescriptorField<ZfaFlightRecord, Object?>(
      'traceId',
      (entity) => entity.traceId,
      (entity, value) => entity.copyWith(traceId: value as String),
    )),
    (ZorphyDescriptorField<ZfaFlightRecord, Object?>(
      'spanId',
      (entity) => entity.spanId,
      (entity, value) => entity.copyWith(spanId: value as String?),
    )),
    (ZorphyDescriptorField<ZfaFlightRecord, Object?>(
      'name',
      (entity) => entity.name,
      (entity, value) => entity.copyWith(name: value as String),
    )),
    (ZorphyDescriptorField<ZfaFlightRecord, Object?>(
      'data',
      (entity) => entity.data,
      (entity, value) => entity.copyWith(data: value as Map<String, Object?>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaFlightRecord.sequencePointer,
    ZfaFlightRecord.kindPointer,
    ZfaFlightRecord.timestampPointer,
    ZfaFlightRecord.traceIdPointer,
    ZfaFlightRecord.spanIdPointer,
    ZfaFlightRecord.namePointer,
    ZfaFlightRecord.dataPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaFlightRecord.sequencePointer,
    ZfaFlightRecord.kindPointer,
    ZfaFlightRecord.timestampPointer,
    ZfaFlightRecord.traceIdPointer,
    ZfaFlightRecord.spanIdPointer,
    ZfaFlightRecord.namePointer,
    ZfaFlightRecord.dataPointer,
  ];

  String get typeName {
    return 'ZfaFlightRecord';
  }

  List<ZorphyDescriptorField<ZfaFlightRecord, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaFlightRecord, Object?>(
        'sequence',
        (entity) => entity.sequence,
        (entity, value) => entity.copyWith(sequence: value as int),
      ),
      ZorphyDescriptorField<ZfaFlightRecord, Object?>(
        'kind',
        (entity) => entity.kind,
        (entity, value) => entity.copyWith(kind: value as ZfaFlightRecordKind),
      ),
      ZorphyDescriptorField<ZfaFlightRecord, Object?>(
        'timestamp',
        (entity) => entity.timestamp,
        (entity, value) => entity.copyWith(timestamp: value as DateTime),
      ),
      ZorphyDescriptorField<ZfaFlightRecord, Object?>(
        'traceId',
        (entity) => entity.traceId,
        (entity, value) => entity.copyWith(traceId: value as String),
      ),
      ZorphyDescriptorField<ZfaFlightRecord, Object?>(
        'spanId',
        (entity) => entity.spanId,
        (entity, value) => entity.copyWith(spanId: value as String?),
      ),
      ZorphyDescriptorField<ZfaFlightRecord, Object?>(
        'name',
        (entity) => entity.name,
        (entity, value) => entity.copyWith(name: value as String),
      ),
      ZorphyDescriptorField<ZfaFlightRecord, Object?>(
        'data',
        (entity) => entity.data,
        (entity, value) => entity.copyWith(data: value as Map<String, Object?>),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaFlightRecord entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaFlightRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaFlightRecord.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaFlightRecord, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaFlightRecord, Object?>? _descriptorByPointer(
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
