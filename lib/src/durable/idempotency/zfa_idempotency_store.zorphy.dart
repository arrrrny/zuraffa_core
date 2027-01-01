// dart format width=80
part of 'zfa_idempotency_store.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaIdempotencyRecord
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  ZfaIdempotencyRecord.fromTrusted({
    required this.requestId,
    required this.ownerId,
    required this.leaseExpiresAtMillis,
    required this.status,
    required this.replayPolicy,
    Map<String, Object?>? wireOutput,
    Map<String, Object?>? partialOutput,
    this.completedAtMillis,
  }) : wireOutput = wireOutput == null
           ? null
           : Map<String, Object?>.unmodifiable(wireOutput),
       partialOutput = partialOutput == null
           ? null
           : Map<String, Object?>.unmodifiable(partialOutput);

  final String requestId;

  final String ownerId;

  final int leaseExpiresAtMillis;

  final ZfaIdempotencyStatus status;

  final ZfaReplayPolicy replayPolicy;

  final Map<String, Object?>? wireOutput;

  final Map<String, Object?>? partialOutput;

  final int? completedAtMillis;

  static const ZfaIdempotencyRecordLenses lenses = ZfaIdempotencyRecordLenses();

  static const ZorphyValueDescriptor<ZfaIdempotencyRecord> descriptor =
      _ZfaIdempotencyRecordDescriptor._();

  static const String requestIdPointer = '/requestId';

  static const String ownerIdPointer = '/ownerId';

  static const String leaseExpiresAtMillisPointer = '/leaseExpiresAtMillis';

  static const String statusPointer = '/status';

  static const String replayPolicyPointer = '/replayPolicy';

  static const String wireOutputPointer = '/wireOutput';

  static const String partialOutputPointer = '/partialOutput';

  static const String completedAtMillisPointer = '/completedAtMillis';

  ZfaIdempotencyRecordCopyWith get copyWith =>
      _ZfaIdempotencyRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaIdempotencyRecord &&
        this.requestId == other.requestId &&
        this.ownerId == other.ownerId &&
        this.leaseExpiresAtMillis == other.leaseExpiresAtMillis &&
        this.status == other.status &&
        this.replayPolicy == other.replayPolicy &&
        ZorphyCollections.equals(this.wireOutput, other.wireOutput) &&
        ZorphyCollections.equals(this.partialOutput, other.partialOutput) &&
        this.completedAtMillis == other.completedAtMillis;
  }

  @override
  int get hashCode => Object.hashAll([
    requestId,
    ownerId,
    leaseExpiresAtMillis,
    status,
    replayPolicy,
    ZorphyCollections.hash(wireOutput),
    ZorphyCollections.hash(partialOutput),
    completedAtMillis,
  ]);

  @override
  String toString() =>
      'ZfaIdempotencyRecord(requestId: ${requestId}, ownerId: ${ownerId}, leaseExpiresAtMillis: ${leaseExpiresAtMillis}, status: ${status}, replayPolicy: ${replayPolicy}, wireOutput: ${wireOutput}, partialOutput: ${partialOutput}, completedAtMillis: ${completedAtMillis})';

  static ZorphyBoundaryResult<ZfaIdempotencyRecord> fromWire(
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
      return BoundaryErr<ZfaIdempotencyRecord>(
        targetType: 'ZfaIdempotencyRecord',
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
          'requestId',
          'ownerId',
          'leaseExpiresAtMillis',
          'status',
          'replayPolicy',
          'wireOutput',
          'partialOutput',
          'completedAtMillis',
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
    final Object? raw_requestId = rawMap['requestId'];
    final String? _requestId = _boundaryAs<String>(
      raw_requestId,
      requestIdPointer,
      violations,
    );
    final Object? raw_ownerId = rawMap['ownerId'];
    final String? _ownerId = _boundaryAs<String>(
      raw_ownerId,
      ownerIdPointer,
      violations,
    );
    final Object? raw_leaseExpiresAtMillis = rawMap['leaseExpiresAtMillis'];
    final int? _leaseExpiresAtMillis = _boundaryAs<int>(
      raw_leaseExpiresAtMillis,
      leaseExpiresAtMillisPointer,
      violations,
    );
    final Object? raw_status = rawMap['status'];
    final ZfaIdempotencyStatus? _status =
        ZorphyPatchWire.enumByName<ZfaIdempotencyStatus>(
          ZfaIdempotencyStatus.values,
          raw_status,
          statusPointer,
          violations,
        );
    final Object? raw_replayPolicy = rawMap['replayPolicy'];
    final ZfaReplayPolicy? _replayPolicy =
        ZorphyPatchWire.enumByName<ZfaReplayPolicy>(
          ZfaReplayPolicy.values,
          raw_replayPolicy,
          replayPolicyPointer,
          violations,
        );
    final Object? raw_wireOutput = rawMap['wireOutput'];
    Map<String, Object?>? _wireOutput;
    if (raw_wireOutput != null) {
      final map_wireOutput = _boundaryObject(
        raw_wireOutput,
        wireOutputPointer,
        violations,
      );
      if (map_wireOutput != null) {
        final decoded_wireOutput = <String, Object?>{};
        for (final entry in map_wireOutput.entries) {
          final path_wireOutput =
              wireOutputPointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
          if (map_wireOutput[entry.key] == null) {
            decoded_wireOutput[entry.key] = null;
          } else {
            final element_wireOutput = _boundaryAs<Object?>(
              map_wireOutput[entry.key],
              path_wireOutput,
              violations,
            );
            if (element_wireOutput != null) {
              decoded_wireOutput[entry.key] = element_wireOutput;
            }
          }
        }
        _wireOutput = decoded_wireOutput;
      }
    }
    final Object? raw_partialOutput = rawMap['partialOutput'];
    Map<String, Object?>? _partialOutput;
    if (raw_partialOutput != null) {
      final map_partialOutput = _boundaryObject(
        raw_partialOutput,
        partialOutputPointer,
        violations,
      );
      if (map_partialOutput != null) {
        final decoded_partialOutput = <String, Object?>{};
        for (final entry in map_partialOutput.entries) {
          final path_partialOutput =
              partialOutputPointer +
              '/' +
              ZorphyPatchWire.pointerToken(entry.key);
          if (map_partialOutput[entry.key] == null) {
            decoded_partialOutput[entry.key] = null;
          } else {
            final element_partialOutput = _boundaryAs<Object?>(
              map_partialOutput[entry.key],
              path_partialOutput,
              violations,
            );
            if (element_partialOutput != null) {
              decoded_partialOutput[entry.key] = element_partialOutput;
            }
          }
        }
        _partialOutput = decoded_partialOutput;
      }
    }
    final Object? raw_completedAtMillis = rawMap['completedAtMillis'];
    int? _completedAtMillis;
    if (raw_completedAtMillis != null) {
      _completedAtMillis = _boundaryAs<int>(
        raw_completedAtMillis,
        completedAtMillisPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaIdempotencyRecord>(
        targetType: 'ZfaIdempotencyRecord',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaIdempotencyRecord>(
      ZfaIdempotencyRecord.fromTrusted(
        requestId: _requestId!,
        ownerId: _ownerId!,
        leaseExpiresAtMillis: _leaseExpiresAtMillis!,
        status: _status!,
        replayPolicy: _replayPolicy!,
        wireOutput: _wireOutput,
        partialOutput: _partialOutput,
        completedAtMillis: _completedAtMillis,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaIdempotencyRecord',
      );
    }
    final map = <String, Object?>{};
    map['requestId'] = this.requestId;
    map['ownerId'] = this.ownerId;
    map['leaseExpiresAtMillis'] = this.leaseExpiresAtMillis;
    map['status'] = EnumName(this.status).name;
    map['replayPolicy'] = EnumName(this.replayPolicy).name;
    final _wireOutput = this.wireOutput;
    if (_wireOutput != null) {
      map['wireOutput'] = _wireOutput;
    }
    final _partialOutput = this.partialOutput;
    if (_partialOutput != null) {
      map['partialOutput'] = _partialOutput;
    }
    final _completedAtMillis = this.completedAtMillis;
    if (_completedAtMillis != null) {
      map['completedAtMillis'] = _completedAtMillis;
    }
    return map;
  }

  static ZorphyBoundaryResult<ZfaIdempotencyRecord> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaIdempotencyRecord.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaIdempotencyRecord].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaIdempotencyRecord, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      requestIdPointer => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: requestIdPointer,
        get: (root) => root.requestId,
        set: (root, value) => root.copyWith(requestId: value as String),
      ),
      ownerIdPointer => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: ownerIdPointer,
        get: (root) => root.ownerId,
        set: (root, value) => root.copyWith(ownerId: value as String),
      ),
      leaseExpiresAtMillisPointer => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: leaseExpiresAtMillisPointer,
        get: (root) => root.leaseExpiresAtMillis,
        set: (root, value) => root.copyWith(leaseExpiresAtMillis: value as int),
      ),
      statusPointer => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: statusPointer,
        get: (root) => root.status,
        set: (root, value) =>
            root.copyWith(status: value as ZfaIdempotencyStatus),
      ),
      replayPolicyPointer => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: replayPolicyPointer,
        get: (root) => root.replayPolicy,
        set: (root, value) =>
            root.copyWith(replayPolicy: value as ZfaReplayPolicy),
      ),
      wireOutputPointer => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: wireOutputPointer,
        get: (root) => root.wireOutput,
        set: (root, value) =>
            root.copyWith(wireOutput: value as Map<String, Object?>?),
      ),
      partialOutputPointer => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: partialOutputPointer,
        get: (root) => root.partialOutput,
        set: (root, value) =>
            root.copyWith(partialOutput: value as Map<String, Object?>?),
      ),
      completedAtMillisPointer => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: completedAtMillisPointer,
        get: (root) => root.completedAtMillis,
        set: (root, value) => root.copyWith(completedAtMillis: value as int?),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaIdempotencyRecordCopyWith {
  ZfaIdempotencyRecord call({
    String? requestId,
    String? ownerId,
    int? leaseExpiresAtMillis,
    ZfaIdempotencyStatus? status,
    ZfaReplayPolicy? replayPolicy,
    Object? wireOutput = _sentinel,
    Object? partialOutput = _sentinel,
    Object? completedAtMillis = _sentinel,
  });
}

final class _ZfaIdempotencyRecordCopyWith
    implements ZfaIdempotencyRecordCopyWith {
  const _ZfaIdempotencyRecordCopyWith(this._value);

  final ZfaIdempotencyRecord _value;

  @override
  ZfaIdempotencyRecord call({
    Object? requestId,
    Object? ownerId,
    Object? leaseExpiresAtMillis,
    Object? status,
    Object? replayPolicy,
    Object? wireOutput = _sentinel,
    Object? partialOutput = _sentinel,
    Object? completedAtMillis = _sentinel,
  }) {
    _value;
    return ZfaIdempotencyRecord.fromTrusted(
      requestId: requestId == null ? _value.requestId : requestId as String,
      ownerId: ownerId == null ? _value.ownerId : ownerId as String,
      leaseExpiresAtMillis: leaseExpiresAtMillis == null
          ? _value.leaseExpiresAtMillis
          : leaseExpiresAtMillis as int,
      status: status == null ? _value.status : status as ZfaIdempotencyStatus,
      replayPolicy: replayPolicy == null
          ? _value.replayPolicy
          : replayPolicy as ZfaReplayPolicy,
      wireOutput: _zorphyCopyWithIdentical(wireOutput, _sentinel)
          ? _value.wireOutput
          : wireOutput as Map<String, Object?>?,
      partialOutput: _zorphyCopyWithIdentical(partialOutput, _sentinel)
          ? _value.partialOutput
          : partialOutput as Map<String, Object?>?,
      completedAtMillis: _zorphyCopyWithIdentical(completedAtMillis, _sentinel)
          ? _value.completedAtMillis
          : completedAtMillis as int?,
    );
  }
}

class ZfaIdempotencyRecordMockData {
  ZfaIdempotencyRecordMockData._();

  static ZfaIdempotencyRecord single({int seed = 0, int depth = 0}) {
    return ZfaIdempotencyRecord.fromTrusted(
      requestId: 'requestid-${seed}',
      ownerId: 'ownerid-${seed}',
      leaseExpiresAtMillis: seed % 97 + 427,
      status: ZfaIdempotencyStatus
          .values[seed % ZfaIdempotencyStatus.values.length],
      replayPolicy:
          ZfaReplayPolicy.values[seed % ZfaReplayPolicy.values.length],
      wireOutput: {},
      partialOutput: {},
      completedAtMillis: seed % 97 + 396,
    );
  }

  static ZfaIdempotencyRecord? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaIdempotencyRecord> list({int count = 10}) {
    return List<ZfaIdempotencyRecord>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaIdempotencyRecordWireFixtures {
  ZfaIdempotencyRecordWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaIdempotencyRecordMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('requestId'));
    maps.add(Map<String, Object?>.of(base)..['requestId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('ownerId'));
    maps.add(Map<String, Object?>.of(base)..['ownerId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('leaseExpiresAtMillis'));
    maps.add(
      Map<String, Object?>.of(base)..['leaseExpiresAtMillis'] = 'not-an-int',
    );
    maps.add(Map<String, Object?>.of(base)..remove('status'));
    maps.add(Map<String, Object?>.of(base)..remove('replayPolicy'));
    maps.add(Map<String, Object?>.of(base)..['wireOutput'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..['partialOutput'] = 'not-a-map');
    maps.add(
      Map<String, Object?>.of(base)..['completedAtMillis'] = 'not-an-int',
    );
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

/// Typed lenses over [ZfaIdempotencyRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaIdempotencyRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaIdempotencyRecordLenses {
  const ZfaIdempotencyRecordLenses();

  ZorphyLens<ZfaIdempotencyRecord, String> get requestId =>
      const ZorphyLens<ZfaIdempotencyRecord, String>(
        path: ZfaIdempotencyRecord.requestIdPointer,
        get: _getRequestId,
        set: _setRequestId,
      );

  static String _getRequestId(ZfaIdempotencyRecord root) => root.requestId;

  static ZfaIdempotencyRecord _setRequestId(
    ZfaIdempotencyRecord root,
    String value,
  ) => root.copyWith(requestId: value);

  ZorphyLens<ZfaIdempotencyRecord, String> get ownerId =>
      const ZorphyLens<ZfaIdempotencyRecord, String>(
        path: ZfaIdempotencyRecord.ownerIdPointer,
        get: _getOwnerId,
        set: _setOwnerId,
      );

  static String _getOwnerId(ZfaIdempotencyRecord root) => root.ownerId;

  static ZfaIdempotencyRecord _setOwnerId(
    ZfaIdempotencyRecord root,
    String value,
  ) => root.copyWith(ownerId: value);

  ZorphyLens<ZfaIdempotencyRecord, int> get leaseExpiresAtMillis =>
      const ZorphyLens<ZfaIdempotencyRecord, int>(
        path: ZfaIdempotencyRecord.leaseExpiresAtMillisPointer,
        get: _getLeaseExpiresAtMillis,
        set: _setLeaseExpiresAtMillis,
      );

  static int _getLeaseExpiresAtMillis(ZfaIdempotencyRecord root) =>
      root.leaseExpiresAtMillis;

  static ZfaIdempotencyRecord _setLeaseExpiresAtMillis(
    ZfaIdempotencyRecord root,
    int value,
  ) => root.copyWith(leaseExpiresAtMillis: value);

  ZorphyLens<ZfaIdempotencyRecord, ZfaIdempotencyStatus> get status =>
      const ZorphyLens<ZfaIdempotencyRecord, ZfaIdempotencyStatus>(
        path: ZfaIdempotencyRecord.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static ZfaIdempotencyStatus _getStatus(ZfaIdempotencyRecord root) =>
      root.status;

  static ZfaIdempotencyRecord _setStatus(
    ZfaIdempotencyRecord root,
    ZfaIdempotencyStatus value,
  ) => root.copyWith(status: value);

  ZorphyLens<ZfaIdempotencyRecord, ZfaReplayPolicy> get replayPolicy =>
      const ZorphyLens<ZfaIdempotencyRecord, ZfaReplayPolicy>(
        path: ZfaIdempotencyRecord.replayPolicyPointer,
        get: _getReplayPolicy,
        set: _setReplayPolicy,
      );

  static ZfaReplayPolicy _getReplayPolicy(ZfaIdempotencyRecord root) =>
      root.replayPolicy;

  static ZfaIdempotencyRecord _setReplayPolicy(
    ZfaIdempotencyRecord root,
    ZfaReplayPolicy value,
  ) => root.copyWith(replayPolicy: value);

  ZorphyLens<ZfaIdempotencyRecord, Map<String, Object?>?> get wireOutput =>
      const ZorphyLens<ZfaIdempotencyRecord, Map<String, Object?>?>(
        path: ZfaIdempotencyRecord.wireOutputPointer,
        get: _getWireOutput,
        set: _setWireOutput,
      );

  static Map<String, Object?>? _getWireOutput(ZfaIdempotencyRecord root) =>
      root.wireOutput;

  static ZfaIdempotencyRecord _setWireOutput(
    ZfaIdempotencyRecord root,
    Map<String, Object?>? value,
  ) => root.copyWith(wireOutput: value);

  ZorphyLens<ZfaIdempotencyRecord, Map<String, Object?>?> get partialOutput =>
      const ZorphyLens<ZfaIdempotencyRecord, Map<String, Object?>?>(
        path: ZfaIdempotencyRecord.partialOutputPointer,
        get: _getPartialOutput,
        set: _setPartialOutput,
      );

  static Map<String, Object?>? _getPartialOutput(ZfaIdempotencyRecord root) =>
      root.partialOutput;

  static ZfaIdempotencyRecord _setPartialOutput(
    ZfaIdempotencyRecord root,
    Map<String, Object?>? value,
  ) => root.copyWith(partialOutput: value);

  ZorphyLens<ZfaIdempotencyRecord, int?> get completedAtMillis =>
      const ZorphyLens<ZfaIdempotencyRecord, int?>(
        path: ZfaIdempotencyRecord.completedAtMillisPointer,
        get: _getCompletedAtMillis,
        set: _setCompletedAtMillis,
      );

  static int? _getCompletedAtMillis(ZfaIdempotencyRecord root) =>
      root.completedAtMillis;

  static ZfaIdempotencyRecord _setCompletedAtMillis(
    ZfaIdempotencyRecord root,
    int? value,
  ) => root.copyWith(completedAtMillis: value);
}

/// Typed field descriptors over [ZfaIdempotencyRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaIdempotencyRecordFields.all`.
abstract final class ZfaIdempotencyRecordFields {
  static const ZorphyField<ZfaIdempotencyRecord, String> requestId =
      ZorphyField<ZfaIdempotencyRecord, String>(
        name: 'requestId',
        jsonKey: 'requestId',
        pointer: ZfaIdempotencyRecord.requestIdPointer,
        get: _getRequestId,
        set: _setRequestId,
      );

  static const ZorphyField<ZfaIdempotencyRecord, String> ownerId =
      ZorphyField<ZfaIdempotencyRecord, String>(
        name: 'ownerId',
        jsonKey: 'ownerId',
        pointer: ZfaIdempotencyRecord.ownerIdPointer,
        get: _getOwnerId,
        set: _setOwnerId,
      );

  static const ZorphyField<ZfaIdempotencyRecord, int> leaseExpiresAtMillis =
      ZorphyField<ZfaIdempotencyRecord, int>(
        name: 'leaseExpiresAtMillis',
        jsonKey: 'leaseExpiresAtMillis',
        pointer: ZfaIdempotencyRecord.leaseExpiresAtMillisPointer,
        get: _getLeaseExpiresAtMillis,
        set: _setLeaseExpiresAtMillis,
      );

  static const ZorphyField<ZfaIdempotencyRecord, ZfaIdempotencyStatus> status =
      ZorphyField<ZfaIdempotencyRecord, ZfaIdempotencyStatus>(
        name: 'status',
        jsonKey: 'status',
        pointer: ZfaIdempotencyRecord.statusPointer,
        get: _getStatus,
        set: _setStatus,
      );

  static const ZorphyField<ZfaIdempotencyRecord, ZfaReplayPolicy> replayPolicy =
      ZorphyField<ZfaIdempotencyRecord, ZfaReplayPolicy>(
        name: 'replayPolicy',
        jsonKey: 'replayPolicy',
        pointer: ZfaIdempotencyRecord.replayPolicyPointer,
        get: _getReplayPolicy,
        set: _setReplayPolicy,
      );

  static const ZorphyField<ZfaIdempotencyRecord, Map<String, Object?>?>
  wireOutput = ZorphyField<ZfaIdempotencyRecord, Map<String, Object?>?>(
    name: 'wireOutput',
    jsonKey: 'wireOutput',
    pointer: ZfaIdempotencyRecord.wireOutputPointer,
    get: _getWireOutput,
    set: _setWireOutput,
  );

  static const ZorphyField<ZfaIdempotencyRecord, Map<String, Object?>?>
  partialOutput = ZorphyField<ZfaIdempotencyRecord, Map<String, Object?>?>(
    name: 'partialOutput',
    jsonKey: 'partialOutput',
    pointer: ZfaIdempotencyRecord.partialOutputPointer,
    get: _getPartialOutput,
    set: _setPartialOutput,
  );

  static const ZorphyField<ZfaIdempotencyRecord, int?> completedAtMillis =
      ZorphyField<ZfaIdempotencyRecord, int?>(
        name: 'completedAtMillis',
        jsonKey: 'completedAtMillis',
        pointer: ZfaIdempotencyRecord.completedAtMillisPointer,
        get: _getCompletedAtMillis,
        set: _setCompletedAtMillis,
      );

  static final List<ZorphyField<ZfaIdempotencyRecord, Object?>> all =
      List.unmodifiable([
        requestId.asObject,
        ownerId.asObject,
        leaseExpiresAtMillis.asObject,
        status.asObject,
        replayPolicy.asObject,
        wireOutput.asObject,
        partialOutput.asObject,
        completedAtMillis.asObject,
      ]);

  static String _getRequestId(ZfaIdempotencyRecord root) => root.requestId;

  static ZfaIdempotencyRecord _setRequestId(
    ZfaIdempotencyRecord root,
    String value,
  ) => root.copyWith(requestId: value);

  static String _getOwnerId(ZfaIdempotencyRecord root) => root.ownerId;

  static ZfaIdempotencyRecord _setOwnerId(
    ZfaIdempotencyRecord root,
    String value,
  ) => root.copyWith(ownerId: value);

  static int _getLeaseExpiresAtMillis(ZfaIdempotencyRecord root) =>
      root.leaseExpiresAtMillis;

  static ZfaIdempotencyRecord _setLeaseExpiresAtMillis(
    ZfaIdempotencyRecord root,
    int value,
  ) => root.copyWith(leaseExpiresAtMillis: value);

  static ZfaIdempotencyStatus _getStatus(ZfaIdempotencyRecord root) =>
      root.status;

  static ZfaIdempotencyRecord _setStatus(
    ZfaIdempotencyRecord root,
    ZfaIdempotencyStatus value,
  ) => root.copyWith(status: value);

  static ZfaReplayPolicy _getReplayPolicy(ZfaIdempotencyRecord root) =>
      root.replayPolicy;

  static ZfaIdempotencyRecord _setReplayPolicy(
    ZfaIdempotencyRecord root,
    ZfaReplayPolicy value,
  ) => root.copyWith(replayPolicy: value);

  static Map<String, Object?>? _getWireOutput(ZfaIdempotencyRecord root) =>
      root.wireOutput;

  static ZfaIdempotencyRecord _setWireOutput(
    ZfaIdempotencyRecord root,
    Map<String, Object?>? value,
  ) => root.copyWith(wireOutput: value);

  static Map<String, Object?>? _getPartialOutput(ZfaIdempotencyRecord root) =>
      root.partialOutput;

  static ZfaIdempotencyRecord _setPartialOutput(
    ZfaIdempotencyRecord root,
    Map<String, Object?>? value,
  ) => root.copyWith(partialOutput: value);

  static int? _getCompletedAtMillis(ZfaIdempotencyRecord root) =>
      root.completedAtMillis;

  static ZfaIdempotencyRecord _setCompletedAtMillis(
    ZfaIdempotencyRecord root,
    int? value,
  ) => root.copyWith(completedAtMillis: value);
}

/// The reflection-free value descriptor for [ZfaIdempotencyRecord] (arrrrny/zorphy#1167).
final class _ZfaIdempotencyRecordDescriptor
    implements ZorphyValueDescriptor<ZfaIdempotencyRecord> {
  const _ZfaIdempotencyRecordDescriptor._();

  static final List<ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
      'requestId',
      (entity) => entity.requestId,
      (entity, value) => entity.copyWith(requestId: value as String),
    )),
    (ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
      'ownerId',
      (entity) => entity.ownerId,
      (entity, value) => entity.copyWith(ownerId: value as String),
    )),
    (ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
      'leaseExpiresAtMillis',
      (entity) => entity.leaseExpiresAtMillis,
      (entity, value) => entity.copyWith(leaseExpiresAtMillis: value as int),
    )),
    (ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
      'status',
      (entity) => entity.status,
      (entity, value) => entity.copyWith(status: value as ZfaIdempotencyStatus),
    )),
    (ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
      'replayPolicy',
      (entity) => entity.replayPolicy,
      (entity, value) =>
          entity.copyWith(replayPolicy: value as ZfaReplayPolicy),
    )),
    (ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
      'wireOutput',
      (entity) => entity.wireOutput,
      (entity, value) =>
          entity.copyWith(wireOutput: value as Map<String, Object?>?),
    )),
    (ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
      'partialOutput',
      (entity) => entity.partialOutput,
      (entity, value) =>
          entity.copyWith(partialOutput: value as Map<String, Object?>?),
    )),
    (ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
      'completedAtMillis',
      (entity) => entity.completedAtMillis,
      (entity, value) => entity.copyWith(completedAtMillis: value as int?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaIdempotencyRecord.requestIdPointer,
    ZfaIdempotencyRecord.ownerIdPointer,
    ZfaIdempotencyRecord.leaseExpiresAtMillisPointer,
    ZfaIdempotencyRecord.statusPointer,
    ZfaIdempotencyRecord.replayPolicyPointer,
    ZfaIdempotencyRecord.wireOutputPointer,
    ZfaIdempotencyRecord.partialOutputPointer,
    ZfaIdempotencyRecord.completedAtMillisPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaIdempotencyRecord.requestIdPointer,
    ZfaIdempotencyRecord.ownerIdPointer,
    ZfaIdempotencyRecord.leaseExpiresAtMillisPointer,
    ZfaIdempotencyRecord.statusPointer,
    ZfaIdempotencyRecord.replayPolicyPointer,
    ZfaIdempotencyRecord.wireOutputPointer,
    ZfaIdempotencyRecord.partialOutputPointer,
    ZfaIdempotencyRecord.completedAtMillisPointer,
  ];

  String get typeName {
    return 'ZfaIdempotencyRecord';
  }

  List<ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
        'requestId',
        (entity) => entity.requestId,
        (entity, value) => entity.copyWith(requestId: value as String),
      ),
      ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
        'ownerId',
        (entity) => entity.ownerId,
        (entity, value) => entity.copyWith(ownerId: value as String),
      ),
      ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
        'leaseExpiresAtMillis',
        (entity) => entity.leaseExpiresAtMillis,
        (entity, value) => entity.copyWith(leaseExpiresAtMillis: value as int),
      ),
      ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
        'status',
        (entity) => entity.status,
        (entity, value) =>
            entity.copyWith(status: value as ZfaIdempotencyStatus),
      ),
      ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
        'replayPolicy',
        (entity) => entity.replayPolicy,
        (entity, value) =>
            entity.copyWith(replayPolicy: value as ZfaReplayPolicy),
      ),
      ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
        'wireOutput',
        (entity) => entity.wireOutput,
        (entity, value) =>
            entity.copyWith(wireOutput: value as Map<String, Object?>?),
      ),
      ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
        'partialOutput',
        (entity) => entity.partialOutput,
        (entity, value) =>
            entity.copyWith(partialOutput: value as Map<String, Object?>?),
      ),
      ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>(
        'completedAtMillis',
        (entity) => entity.completedAtMillis,
        (entity, value) => entity.copyWith(completedAtMillis: value as int?),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaIdempotencyRecord entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaIdempotencyRecord> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaIdempotencyRecord.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaIdempotencyRecord, Object?>?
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
