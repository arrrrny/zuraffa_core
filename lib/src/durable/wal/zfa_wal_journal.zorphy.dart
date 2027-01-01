// dart format width=80
part of 'zfa_wal_journal.dart';

// ignore_for_file: type=lint
final class ZfaWalRecord
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaWalRecord({
    required this.sequence,
    required this.intentName,
    required this.intentDigest,
    this.wirePayload = const <String, Object?>{},
    this.replaySafe = false,
    required this.status,
  });

  ZfaWalRecord.fromTrusted({
    required this.sequence,
    required this.intentName,
    required this.intentDigest,
    Map<String, Object?> wirePayload = const <String, Object?>{},
    this.replaySafe = false,
    required this.status,
  }) : wirePayload = Map<String, Object?>.unmodifiable(wirePayload);

  final int sequence;

  final String intentName;

  final String intentDigest;

  final Map<String, Object?> wirePayload;

  final bool replaySafe;

  final ZfaWalStatus status;

  static const ZfaWalRecordLenses lenses = ZfaWalRecordLenses();

  static const ZorphyValueDescriptor<ZfaWalRecord> descriptor =
      _ZfaWalRecordDescriptor._();

  static const String sequencePointer = '/sequence';

  static const String intentNamePointer = '/intentName';

  static const String intentDigestPointer = '/intentDigest';

  static const String wirePayloadPointer = '/wirePayload';

  static const String replaySafePointer = '/replaySafe';

  static const String statusPointer = '/status';

  ZfaWalRecordCopyWith get copyWith => _ZfaWalRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaWalRecord &&
        this.sequence == other.sequence &&
        this.intentName == other.intentName &&
        this.intentDigest == other.intentDigest &&
        ZorphyCollections.equals(this.wirePayload, other.wirePayload) &&
        this.replaySafe == other.replaySafe &&
        this.status == other.status;
  }

  @override
  int get hashCode => Object.hashAll([
    sequence,
    intentName,
    intentDigest,
    ZorphyCollections.hash(wirePayload),
    replaySafe,
    status,
  ]);

  @override
  String toString() =>
      'ZfaWalRecord(sequence: ${sequence}, intentName: ${intentName}, intentDigest: ${intentDigest}, wirePayload: ${wirePayload}, replaySafe: ${replaySafe}, status: ${status})';

  static ZorphyBoundaryResult<ZfaWalRecord> fromWire(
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
      return BoundaryErr<ZfaWalRecord>(
        targetType: 'ZfaWalRecord',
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
          'intentName',
          'intentDigest',
          'wirePayload',
          'replaySafe',
          'status',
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
    final Object? raw_intentName = rawMap['intentName'];
    final String? _intentName = _boundaryAs<String>(
      raw_intentName,
      intentNamePointer,
      violations,
    );
    final Object? raw_intentDigest = rawMap['intentDigest'];
    final String? _intentDigest = _boundaryAs<String>(
      raw_intentDigest,
      intentDigestPointer,
      violations,
    );
    final Object? raw_wirePayload = rawMap['wirePayload'];
    Map<String, Object?>? _wirePayload;
    if (rawMap.containsKey('wirePayload')) {
      final map_wirePayload = _boundaryObject(
        raw_wirePayload,
        wirePayloadPointer,
        violations,
      );
      if (map_wirePayload != null) {
        final decoded_wirePayload = <String, Object?>{};
        for (final entry in map_wirePayload.entries) {
          final path_wirePayload =
              wirePayloadPointer +
              '/' +
              ZorphyPatchWire.pointerToken(entry.key);
          if (map_wirePayload[entry.key] == null) {
            decoded_wirePayload[entry.key] = null;
          } else {
            final element_wirePayload = _boundaryAs<Object?>(
              map_wirePayload[entry.key],
              path_wirePayload,
              violations,
            );
            if (element_wirePayload != null) {
              decoded_wirePayload[entry.key] = element_wirePayload;
            }
          }
        }
        _wirePayload = decoded_wirePayload;
      }
    }
    final Object? raw_replaySafe = rawMap['replaySafe'];
    bool? _replaySafe;
    if (rawMap.containsKey('replaySafe')) {
      _replaySafe = _boundaryAs<bool>(
        raw_replaySafe,
        replaySafePointer,
        violations,
      );
    }
    final Object? raw_status = rawMap['status'];
    final ZfaWalStatus? _status = ZorphyPatchWire.enumByName<ZfaWalStatus>(
      ZfaWalStatus.values,
      raw_status,
      statusPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaWalRecord>(
        targetType: 'ZfaWalRecord',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaWalRecord>(
      ZfaWalRecord.fromTrusted(
        sequence: _sequence!,
        intentName: _intentName!,
        intentDigest: _intentDigest!,
        wirePayload: rawMap.containsKey('wirePayload')
            ? _wirePayload!
            : _zorphyDefault_wirePayload(),
        replaySafe: rawMap.containsKey('replaySafe')
            ? _replaySafe!
            : _zorphyDefault_replaySafe(),
        status: _status!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaWalRecord',
      );
    }
    final map = <String, Object?>{};
    map['sequence'] = this.sequence;
    map['intentName'] = this.intentName;
    map['intentDigest'] = this.intentDigest;
    map['wirePayload'] = this.wirePayload;
    map['replaySafe'] = this.replaySafe;
    map['status'] = EnumName(this.status).name;
    return map;
  }

  static Map<String, Object?> _zorphyDefault_wirePayload() {
    return const <String, Object?>{};
  }

  static bool _zorphyDefault_replaySafe() {
    return false;
  }

  static ZorphyBoundaryResult<ZfaWalRecord> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaWalRecord.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaWalRecord].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaWalRecord, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      sequencePointer => ZorphyLens<ZfaWalRecord, Object?>(
        path: sequencePointer,
        get: (root) => root.sequence,
        set: (root, value) => root.copyWith(sequence: value as int),
      ),
      intentNamePointer => ZorphyLens<ZfaWalRecord, Object?>(
        path: intentNamePointer,
        get: (root) => root.intentName,
        set: (root, value) => root.copyWith(intentName: value as String),
      ),
      intentDigestPointer => ZorphyLens<ZfaWalRecord, Object?>(
        path: intentDigestPointer,
        get: (root) => root.intentDigest,
        set: (root, value) => root.copyWith(intentDigest: value as String),
      ),
      wirePayloadPointer => ZorphyLens<ZfaWalRecord, Object?>(
        path: wirePayloadPointer,
        get: (root) => root.wirePayload,
        set: (root, value) =>
            root.copyWith(wirePayload: value as Map<String, Object?>),
      ),
      replaySafePointer => ZorphyLens<ZfaWalRecord, Object?>(
        path: replaySafePointer,
        get: (root) => root.replaySafe,
        set: (root, value) => root.copyWith(replaySafe: value as bool),
      ),
      statusPointer => ZorphyLens<ZfaWalRecord, Object?>(
        path: statusPointer,
        get: (root) => root.status,
        set: (root, value) => root.copyWith(status: value as ZfaWalStatus),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaWalRecordCopyWith {
  ZfaWalRecord call({
    int? sequence,
    String? intentName,
    String? intentDigest,
    Map<String, Object?>? wirePayload,
    bool? replaySafe,
    ZfaWalStatus? status,
  });
}

final class _ZfaWalRecordCopyWith implements ZfaWalRecordCopyWith {
  const _ZfaWalRecordCopyWith(this._value);

  final ZfaWalRecord _value;

  @override
  ZfaWalRecord call({
    Object? sequence,
    Object? intentName,
    Object? intentDigest,
    Object? wirePayload,
    Object? replaySafe,
    Object? status,
  }) {
    _value;
    return ZfaWalRecord.fromTrusted(
      sequence: sequence == null ? _value.sequence : sequence as int,
      intentName: intentName == null ? _value.intentName : intentName as String,
      intentDigest: intentDigest == null
          ? _value.intentDigest
          : intentDigest as String,
      wirePayload: wirePayload == null
          ? _value.wirePayload
          : wirePayload as Map<String, Object?>,
      replaySafe: replaySafe == null ? _value.replaySafe : replaySafe as bool,
      status: status == null ? _value.status : status as ZfaWalStatus,
    );
  }
}

class ZfaWalRecordMockData {
  ZfaWalRecordMockData._();

  static ZfaWalRecord single({int seed = 0, int depth = 0}) {
    return ZfaWalRecord.fromTrusted(
      sequence: seed % 97 + 337,
      intentName: 'intentname-${seed}',
      intentDigest: 'intentdigest-${seed}',
      wirePayload: {},
      replaySafe: seed.isEven,
      status: ZfaWalStatus.values[seed % ZfaWalStatus.values.length],
    );
  }

  static ZfaWalRecord? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaWalRecord> list({int count = 10}) {
    return List<ZfaWalRecord>.generate(count, (index) => single(seed: index));
  }
}

class ZfaWalRecordWireFixtures {
  ZfaWalRecordWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaWalRecordMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sequence'));
    maps.add(Map<String, Object?>.of(base)..['sequence'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('intentName'));
    maps.add(Map<String, Object?>.of(base)..['intentName'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('intentDigest'));
    maps.add(Map<String, Object?>.of(base)..['intentDigest'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['wirePayload'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..['replaySafe'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..remove('status'));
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

/// Typed lenses over [ZfaWalRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaWalRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaWalRecordLenses {
  const ZfaWalRecordLenses();

  ZorphyLens<ZfaWalRecord, int> get sequence =>
      const ZorphyLens<ZfaWalRecord, int>(
        path: ZfaWalRecord.sequencePointer,
        get: _getSequence,
        set: _setSequence,
      );

  static int _getSequence(ZfaWalRecord root) => root.sequence;

  static ZfaWalRecord _setSequence(ZfaWalRecord root, int value) =>
      root.copyWith(sequence: value);

  ZorphyLens<ZfaWalRecord, String> get intentName =>
      const ZorphyLens<ZfaWalRecord, String>(
        path: ZfaWalRecord.intentNamePointer,
        get: _getIntentName,
        set: _setIntentName,
      );

  static String _getIntentName(ZfaWalRecord root) => root.intentName;

  static ZfaWalRecord _setIntentName(ZfaWalRecord root, String value) =>
      root.copyWith(intentName: value);

  ZorphyLens<ZfaWalRecord, String> get intentDigest =>
      const ZorphyLens<ZfaWalRecord, String>(
        path: ZfaWalRecord.intentDigestPointer,
        get: _getIntentDigest,
        set: _setIntentDigest,
      );

  static String _getIntentDigest(ZfaWalRecord root) => root.intentDigest;

  static ZfaWalRecord _setIntentDigest(ZfaWalRecord root, String value) =>
      root.copyWith(intentDigest: value);

  ZorphyLens<ZfaWalRecord, Map<String, Object?>> get wirePayload =>
      const ZorphyLens<ZfaWalRecord, Map<String, Object?>>(
        path: ZfaWalRecord.wirePayloadPointer,
        get: _getWirePayload,
        set: _setWirePayload,
      );

  static Map<String, Object?> _getWirePayload(ZfaWalRecord root) =>
      root.wirePayload;

  static ZfaWalRecord _setWirePayload(
    ZfaWalRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(wirePayload: value);

  ZorphyLens<ZfaWalRecord, bool> get replaySafe =>
      const ZorphyLens<ZfaWalRecord, bool>(
        path: ZfaWalRecord.replaySafePointer,
        get: _getReplaySafe,
        set: _setReplaySafe,
      );

  static bool _getReplaySafe(ZfaWalRecord root) => root.replaySafe;

  static ZfaWalRecord _setReplaySafe(ZfaWalRecord root, bool value) =>
      root.copyWith(replaySafe: value);

  ZorphyLens<ZfaWalRecord, ZfaWalStatus> get status =>
      const ZorphyLens<ZfaWalRecord, ZfaWalStatus>(
        path: ZfaWalRecord.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static ZfaWalStatus _getStatus(ZfaWalRecord root) => root.status;

  static ZfaWalRecord _setStatus(ZfaWalRecord root, ZfaWalStatus value) =>
      root.copyWith(status: value);
}

/// Typed field descriptors over [ZfaWalRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaWalRecordFields.all`.
abstract final class ZfaWalRecordFields {
  static const ZorphyField<ZfaWalRecord, int> sequence =
      ZorphyField<ZfaWalRecord, int>(
        name: 'sequence',
        jsonKey: 'sequence',
        pointer: ZfaWalRecord.sequencePointer,
        get: _getSequence,
        set: _setSequence,
      );

  static const ZorphyField<ZfaWalRecord, String> intentName =
      ZorphyField<ZfaWalRecord, String>(
        name: 'intentName',
        jsonKey: 'intentName',
        pointer: ZfaWalRecord.intentNamePointer,
        get: _getIntentName,
        set: _setIntentName,
      );

  static const ZorphyField<ZfaWalRecord, String> intentDigest =
      ZorphyField<ZfaWalRecord, String>(
        name: 'intentDigest',
        jsonKey: 'intentDigest',
        pointer: ZfaWalRecord.intentDigestPointer,
        get: _getIntentDigest,
        set: _setIntentDigest,
      );

  static const ZorphyField<ZfaWalRecord, Map<String, Object?>> wirePayload =
      ZorphyField<ZfaWalRecord, Map<String, Object?>>(
        name: 'wirePayload',
        jsonKey: 'wirePayload',
        pointer: ZfaWalRecord.wirePayloadPointer,
        get: _getWirePayload,
        set: _setWirePayload,
      );

  static const ZorphyField<ZfaWalRecord, bool> replaySafe =
      ZorphyField<ZfaWalRecord, bool>(
        name: 'replaySafe',
        jsonKey: 'replaySafe',
        pointer: ZfaWalRecord.replaySafePointer,
        get: _getReplaySafe,
        set: _setReplaySafe,
      );

  static const ZorphyField<ZfaWalRecord, ZfaWalStatus> status =
      ZorphyField<ZfaWalRecord, ZfaWalStatus>(
        name: 'status',
        jsonKey: 'status',
        pointer: ZfaWalRecord.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static final List<ZorphyField<ZfaWalRecord, Object?>> all = List.unmodifiable(
    [
      sequence.asObject,
      intentName.asObject,
      intentDigest.asObject,
      wirePayload.asObject,
      replaySafe.asObject,
      status.asObject,
    ],
  );

  static int _getSequence(ZfaWalRecord root) => root.sequence;

  static ZfaWalRecord _setSequence(ZfaWalRecord root, int value) =>
      root.copyWith(sequence: value);

  static String _getIntentName(ZfaWalRecord root) => root.intentName;

  static ZfaWalRecord _setIntentName(ZfaWalRecord root, String value) =>
      root.copyWith(intentName: value);

  static String _getIntentDigest(ZfaWalRecord root) => root.intentDigest;

  static ZfaWalRecord _setIntentDigest(ZfaWalRecord root, String value) =>
      root.copyWith(intentDigest: value);

  static Map<String, Object?> _getWirePayload(ZfaWalRecord root) =>
      root.wirePayload;

  static ZfaWalRecord _setWirePayload(
    ZfaWalRecord root,
    Map<String, Object?> value,
  ) => root.copyWith(wirePayload: value);

  static bool _getReplaySafe(ZfaWalRecord root) => root.replaySafe;

  static ZfaWalRecord _setReplaySafe(ZfaWalRecord root, bool value) =>
      root.copyWith(replaySafe: value);

  static ZfaWalStatus _getStatus(ZfaWalRecord root) => root.status;

  static ZfaWalRecord _setStatus(ZfaWalRecord root, ZfaWalStatus value) =>
      root.copyWith(status: value);
}

/// The reflection-free value descriptor for [ZfaWalRecord] (arrrrny/zorphy#1167).
final class _ZfaWalRecordDescriptor
    implements ZorphyValueDescriptor<ZfaWalRecord> {
  const _ZfaWalRecordDescriptor._();

  static final List<ZorphyDescriptorField<ZfaWalRecord, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaWalRecord, Object?>(
      'sequence',
      (entity) => entity.sequence,
      (entity, value) => entity.copyWith(sequence: value as int),
    )),
    (ZorphyDescriptorField<ZfaWalRecord, Object?>(
      'intentName',
      (entity) => entity.intentName,
      (entity, value) => entity.copyWith(intentName: value as String),
    )),
    (ZorphyDescriptorField<ZfaWalRecord, Object?>(
      'intentDigest',
      (entity) => entity.intentDigest,
      (entity, value) => entity.copyWith(intentDigest: value as String),
    )),
    (ZorphyDescriptorField<ZfaWalRecord, Object?>(
      'wirePayload',
      (entity) => entity.wirePayload,
      (entity, value) =>
          entity.copyWith(wirePayload: value as Map<String, Object?>),
    )),
    (ZorphyDescriptorField<ZfaWalRecord, Object?>(
      'replaySafe',
      (entity) => entity.replaySafe,
      (entity, value) => entity.copyWith(replaySafe: value as bool),
    )),
    (ZorphyDescriptorField<ZfaWalRecord, Object?>(
      'status',
      (entity) => entity.status,
      (entity, value) => entity.copyWith(status: value as ZfaWalStatus),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaWalRecord.sequencePointer,
    ZfaWalRecord.intentNamePointer,
    ZfaWalRecord.intentDigestPointer,
    ZfaWalRecord.wirePayloadPointer,
    ZfaWalRecord.replaySafePointer,
    ZfaWalRecord.statusPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaWalRecord.sequencePointer,
    ZfaWalRecord.intentNamePointer,
    ZfaWalRecord.intentDigestPointer,
    ZfaWalRecord.wirePayloadPointer,
    ZfaWalRecord.replaySafePointer,
    ZfaWalRecord.statusPointer,
  ];

  String get typeName {
    return 'ZfaWalRecord';
  }

  List<ZorphyDescriptorField<ZfaWalRecord, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaWalRecord, Object?>(
        'sequence',
        (entity) => entity.sequence,
        (entity, value) => entity.copyWith(sequence: value as int),
      ),
      ZorphyDescriptorField<ZfaWalRecord, Object?>(
        'intentName',
        (entity) => entity.intentName,
        (entity, value) => entity.copyWith(intentName: value as String),
      ),
      ZorphyDescriptorField<ZfaWalRecord, Object?>(
        'intentDigest',
        (entity) => entity.intentDigest,
        (entity, value) => entity.copyWith(intentDigest: value as String),
      ),
      ZorphyDescriptorField<ZfaWalRecord, Object?>(
        'wirePayload',
        (entity) => entity.wirePayload,
        (entity, value) =>
            entity.copyWith(wirePayload: value as Map<String, Object?>),
      ),
      ZorphyDescriptorField<ZfaWalRecord, Object?>(
        'replaySafe',
        (entity) => entity.replaySafe,
        (entity, value) => entity.copyWith(replaySafe: value as bool),
      ),
      ZorphyDescriptorField<ZfaWalRecord, Object?>(
        'status',
        (entity) => entity.status,
        (entity, value) => entity.copyWith(status: value as ZfaWalStatus),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaWalRecord entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaWalRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaWalRecord.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaWalRecord, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaWalRecord, Object?>? _descriptorByPointer(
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
