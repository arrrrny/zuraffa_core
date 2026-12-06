// dart format width=80
part of 'zfa_wal_journal.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaWalRecord implements ZorphyValueBase {
  ZfaWalRecord.fromTrusted({
    required this.sequence,
    required this.intentName,
    required this.intentDigest,
    required this.status,
    Map<String, Object?>? wirePayload,
    required this.replaySafe,
  }) : wirePayload = wirePayload == null
           ? null
           : Map<String, Object?>.of(wirePayload);

  final int sequence;

  final String intentName;

  final String intentDigest;

  final ZfaWalStatus status;

  final Map<String, Object?>? wirePayload;

  final bool replaySafe;

  static const ZfaWalRecordLenses lenses = ZfaWalRecordLenses();

  ZfaWalRecordCopyWith get copyWith => _ZfaWalRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaWalRecord &&
        this.sequence == other.sequence &&
        this.intentName == other.intentName &&
        this.intentDigest == other.intentDigest &&
        this.status == other.status &&
        ZorphyCollections.equals(this.wirePayload, other.wirePayload) &&
        this.replaySafe == other.replaySafe;
  }

  @override
  int get hashCode => Object.hashAll([
    sequence,
    intentName,
    intentDigest,
    status,
    ZorphyCollections.hash(wirePayload),
    replaySafe,
  ]);

  @override
  String toString() =>
      'ZfaWalRecord(sequence: ${sequence}, intentName: ${intentName}, intentDigest: ${intentDigest}, status: ${status}, wirePayload: ${wirePayload}, replaySafe: ${replaySafe})';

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
          'status',
          'wirePayload',
          'replaySafe',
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
      '/sequence',
      violations,
    );
    final Object? raw_intentName = rawMap['intentName'];
    final String? _intentName = _boundaryAs<String>(
      raw_intentName,
      '/intentName',
      violations,
    );
    final Object? raw_intentDigest = rawMap['intentDigest'];
    final String? _intentDigest = _boundaryAs<String>(
      raw_intentDigest,
      '/intentDigest',
      violations,
    );
    final Object? raw_status = rawMap['status'];
    final ZfaWalStatus? _status = ZorphyPatchWire.enumByName<ZfaWalStatus>(
      ZfaWalStatus.values,
      raw_status,
      '/status',
      violations,
    );
    final Object? raw_wirePayload = rawMap['wirePayload'];
    Map<String, Object?>? _wirePayload;
    if (raw_wirePayload != null) {
      final map_wirePayload = _boundaryObject(
        raw_wirePayload,
        '/wirePayload',
        violations,
      );
      if (map_wirePayload != null) {
        final decoded_wirePayload = <String, Object?>{};
        for (final entry in map_wirePayload.entries) {
          final path_wirePayload =
              '/wirePayload' + '/' + ZorphyPatchWire.pointerToken(entry.key);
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
    final bool? _replaySafe = _boundaryAs<bool>(
      raw_replaySafe,
      '/replaySafe',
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
        status: _status!,
        wirePayload: _wirePayload,
        replaySafe: _replaySafe!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaWalRecord',
      );
    }
    final map = <String, Object?>{};
    map['sequence'] = this.sequence;
    map['intentName'] = this.intentName;
    map['intentDigest'] = this.intentDigest;
    map['status'] = this.status.name;
    final _wirePayload = this.wirePayload;
    if (_wirePayload != null) {
      map['wirePayload'] = _wirePayload;
    }
    map['replaySafe'] = this.replaySafe;
    return map;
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
      '/sequence' => ZorphyLens<ZfaWalRecord, Object?>(
        path: '/sequence',
        get: (root) => root.sequence,
        set: (root, value) => root.copyWith(sequence: value as int),
      ),
      '/intentName' => ZorphyLens<ZfaWalRecord, Object?>(
        path: '/intentName',
        get: (root) => root.intentName,
        set: (root, value) => root.copyWith(intentName: value as String),
      ),
      '/intentDigest' => ZorphyLens<ZfaWalRecord, Object?>(
        path: '/intentDigest',
        get: (root) => root.intentDigest,
        set: (root, value) => root.copyWith(intentDigest: value as String),
      ),
      '/status' => ZorphyLens<ZfaWalRecord, Object?>(
        path: '/status',
        get: (root) => root.status,
        set: (root, value) => root.copyWith(status: value as ZfaWalStatus),
      ),
      '/wirePayload' => ZorphyLens<ZfaWalRecord, Object?>(
        path: '/wirePayload',
        get: (root) => root.wirePayload,
        set: (root, value) =>
            root.copyWith(wirePayload: value as Map<String, Object?>?),
      ),
      '/replaySafe' => ZorphyLens<ZfaWalRecord, Object?>(
        path: '/replaySafe',
        get: (root) => root.replaySafe,
        set: (root, value) => root.copyWith(replaySafe: value as bool),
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
    ZfaWalStatus? status,
    Map<String, Object?>? wirePayload,
    bool? replaySafe,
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
    Object? status,
    Object? wirePayload = _sentinel,
    Object? replaySafe,
  }) {
    _value;
    return ZfaWalRecord.fromTrusted(
      sequence: sequence == null ? _value.sequence : sequence as int,
      intentName: intentName == null ? _value.intentName : intentName as String,
      intentDigest: intentDigest == null
          ? _value.intentDigest
          : intentDigest as String,
      status: status == null ? _value.status : status as ZfaWalStatus,
      wirePayload: _zorphyCopyWithIdentical(wirePayload, _sentinel)
          ? _value.wirePayload
          : wirePayload as Map<String, Object?>?,
      replaySafe: replaySafe == null ? _value.replaySafe : replaySafe as bool,
    );
  }
}

class ZfaWalRecordMockData {
  ZfaWalRecordMockData._();

  static ZfaWalRecord single({int seed = 0}) {
    return ZfaWalRecord.fromTrusted(
      sequence: seed % 97 + 337,
      intentName: 'intentname-${seed}',
      intentDigest: 'intentdigest-${seed}',
      status: ZfaWalStatus.values[seed % ZfaWalStatus.values.length],
      wirePayload: {},
      replaySafe: seed.isEven,
    );
  }

  static List<ZfaWalRecord> list({int count = 10}) {
    return List<ZfaWalRecord>.generate(count, (index) => single(seed: index));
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

/// Typed lenses over [ZfaWalRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaWalRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaWalRecordLenses {
  const ZfaWalRecordLenses();

  ZorphyLens<ZfaWalRecord, int> get sequence =>
      const ZorphyLens<ZfaWalRecord, int>(
        path: '/sequence',
        get: _getSequence,
        set: _setSequence,
      );

  static int _getSequence(ZfaWalRecord root) => root.sequence;

  static ZfaWalRecord _setSequence(ZfaWalRecord root, int value) =>
      root.copyWith(sequence: value);

  ZorphyLens<ZfaWalRecord, String> get intentName =>
      const ZorphyLens<ZfaWalRecord, String>(
        path: '/intentName',
        get: _getIntentName,
        set: _setIntentName,
      );

  static String _getIntentName(ZfaWalRecord root) => root.intentName;

  static ZfaWalRecord _setIntentName(ZfaWalRecord root, String value) =>
      root.copyWith(intentName: value);

  ZorphyLens<ZfaWalRecord, String> get intentDigest =>
      const ZorphyLens<ZfaWalRecord, String>(
        path: '/intentDigest',
        get: _getIntentDigest,
        set: _setIntentDigest,
      );

  static String _getIntentDigest(ZfaWalRecord root) => root.intentDigest;

  static ZfaWalRecord _setIntentDigest(ZfaWalRecord root, String value) =>
      root.copyWith(intentDigest: value);

  ZorphyLens<ZfaWalRecord, ZfaWalStatus> get status =>
      const ZorphyLens<ZfaWalRecord, ZfaWalStatus>(
        path: '/status',
        get: _getStatus,
        set: _setStatus,
      );

  static ZfaWalStatus _getStatus(ZfaWalRecord root) => root.status;

  static ZfaWalRecord _setStatus(ZfaWalRecord root, ZfaWalStatus value) =>
      root.copyWith(status: value);

  ZorphyLens<ZfaWalRecord, Map<String, Object?>?> get wirePayload =>
      const ZorphyLens<ZfaWalRecord, Map<String, Object?>?>(
        path: '/wirePayload',
        get: _getWirePayload,
        set: _setWirePayload,
      );

  static Map<String, Object?>? _getWirePayload(ZfaWalRecord root) =>
      root.wirePayload;

  static ZfaWalRecord _setWirePayload(
    ZfaWalRecord root,
    Map<String, Object?>? value,
  ) => root.copyWith(wirePayload: value);

  ZorphyLens<ZfaWalRecord, bool> get replaySafe =>
      const ZorphyLens<ZfaWalRecord, bool>(
        path: '/replaySafe',
        get: _getReplaySafe,
        set: _setReplaySafe,
      );

  static bool _getReplaySafe(ZfaWalRecord root) => root.replaySafe;

  static ZfaWalRecord _setReplaySafe(ZfaWalRecord root, bool value) =>
      root.copyWith(replaySafe: value);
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
        pointer: '/sequence',
        get: _getSequence,
        set: _setSequence,
      );

  static const ZorphyField<ZfaWalRecord, String> intentName =
      ZorphyField<ZfaWalRecord, String>(
        name: 'intentName',
        jsonKey: 'intentName',
        pointer: '/intentName',
        get: _getIntentName,
        set: _setIntentName,
      );

  static const ZorphyField<ZfaWalRecord, String> intentDigest =
      ZorphyField<ZfaWalRecord, String>(
        name: 'intentDigest',
        jsonKey: 'intentDigest',
        pointer: '/intentDigest',
        get: _getIntentDigest,
        set: _setIntentDigest,
      );

  static const ZorphyField<ZfaWalRecord, ZfaWalStatus> status =
      ZorphyField<ZfaWalRecord, ZfaWalStatus>(
        name: 'status',
        jsonKey: 'status',
        pointer: '/status',
        get: _getStatus,
        set: _setStatus,
      );

  static const ZorphyField<ZfaWalRecord, Map<String, Object?>?> wirePayload =
      ZorphyField<ZfaWalRecord, Map<String, Object?>?>(
        name: 'wirePayload',
        jsonKey: 'wirePayload',
        pointer: '/wirePayload',
        get: _getWirePayload,
        set: _setWirePayload,
      );

  static const ZorphyField<ZfaWalRecord, bool> replaySafe =
      ZorphyField<ZfaWalRecord, bool>(
        name: 'replaySafe',
        jsonKey: 'replaySafe',
        pointer: '/replaySafe',
        get: _getReplaySafe,
        set: _setReplaySafe,
      );

  static final List<ZorphyField<ZfaWalRecord, Object?>> all =
      List.unmodifiable([
        sequence.asObject,
        intentName.asObject,
        intentDigest.asObject,
        status.asObject,
        wirePayload.asObject,
        replaySafe.asObject,
      ]);

  static int _getSequence(ZfaWalRecord root) => root.sequence;

  static ZfaWalRecord _setSequence(ZfaWalRecord root, int value) =>
      root.copyWith(sequence: value);

  static String _getIntentName(ZfaWalRecord root) => root.intentName;

  static ZfaWalRecord _setIntentName(ZfaWalRecord root, String value) =>
      root.copyWith(intentName: value);

  static String _getIntentDigest(ZfaWalRecord root) => root.intentDigest;

  static ZfaWalRecord _setIntentDigest(ZfaWalRecord root, String value) =>
      root.copyWith(intentDigest: value);

  static ZfaWalStatus _getStatus(ZfaWalRecord root) => root.status;

  static ZfaWalRecord _setStatus(ZfaWalRecord root, ZfaWalStatus value) =>
      root.copyWith(status: value);

  static Map<String, Object?>? _getWirePayload(ZfaWalRecord root) =>
      root.wirePayload;

  static ZfaWalRecord _setWirePayload(
    ZfaWalRecord root,
    Map<String, Object?>? value,
  ) => root.copyWith(wirePayload: value);

  static bool _getReplaySafe(ZfaWalRecord root) => root.replaySafe;

  static ZfaWalRecord _setReplaySafe(ZfaWalRecord root, bool value) =>
      root.copyWith(replaySafe: value);
}
