// dart format width=80
part of 'zfa_idempotency_record.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaIdempotencyRecord implements ZorphyValueBase {
  const ZfaIdempotencyRecord.fromTrusted({
    required this.key,
    required this.fingerprint,
    this.result,
    required this.committed,
  });

  final String key;

  final String fingerprint;

  final String? result;

  final bool committed;

  static const ZfaIdempotencyRecordLenses lenses = ZfaIdempotencyRecordLenses();

  ZfaIdempotencyRecordCopyWith get copyWith =>
      _ZfaIdempotencyRecordCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaIdempotencyRecord &&
        this.key == other.key &&
        this.fingerprint == other.fingerprint &&
        this.result == other.result &&
        this.committed == other.committed;
  }

  @override
  int get hashCode => Object.hashAll([key, fingerprint, result, committed]);

  @override
  String toString() =>
      'ZfaIdempotencyRecord(key: ${key}, fingerprint: ${fingerprint}, result: ${result}, committed: ${committed})';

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
          'key',
          'fingerprint',
          'result',
          'committed',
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
    final Object? raw_key = rawMap['key'];
    final String? _key = _boundaryAs<String>(raw_key, '/key', violations);
    final Object? raw_fingerprint = rawMap['fingerprint'];
    final String? _fingerprint = _boundaryAs<String>(
      raw_fingerprint,
      '/fingerprint',
      violations,
    );
    final Object? raw_result = rawMap['result'];
    String? _result;
    if (raw_result != null) {
      _result = _boundaryAs<String>(raw_result, '/result', violations);
    }
    final Object? raw_committed = rawMap['committed'];
    final bool? _committed = _boundaryAs<bool>(
      raw_committed,
      '/committed',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaIdempotencyRecord>(
        targetType: 'ZfaIdempotencyRecord',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaIdempotencyRecord>(
      ZfaIdempotencyRecord.fromTrusted(
        key: _key!,
        fingerprint: _fingerprint!,
        result: _result,
        committed: _committed!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaIdempotencyRecord',
      );
    }
    final map = <String, Object?>{};
    map['key'] = this.key;
    map['fingerprint'] = this.fingerprint;
    final _result = this.result;
    if (_result != null) {
      map['result'] = _result;
    }
    map['committed'] = this.committed;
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
      '/key' => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: '/key',
        get: (root) => root.key,
        set: (root, value) => root.copyWith(key: value as String),
      ),
      '/fingerprint' => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: '/fingerprint',
        get: (root) => root.fingerprint,
        set: (root, value) => root.copyWith(fingerprint: value as String),
      ),
      '/result' => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: '/result',
        get: (root) => root.result,
        set: (root, value) => root.copyWith(result: value as String?),
      ),
      '/committed' => ZorphyLens<ZfaIdempotencyRecord, Object?>(
        path: '/committed',
        get: (root) => root.committed,
        set: (root, value) => root.copyWith(committed: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaIdempotencyRecordCopyWith {
  ZfaIdempotencyRecord call({
    String? key,
    String? fingerprint,
    String? result,
    bool? committed,
  });
}

final class _ZfaIdempotencyRecordCopyWith
    implements ZfaIdempotencyRecordCopyWith {
  const _ZfaIdempotencyRecordCopyWith(this._value);

  final ZfaIdempotencyRecord _value;

  @override
  ZfaIdempotencyRecord call({
    Object? key,
    Object? fingerprint,
    Object? result = _sentinel,
    Object? committed,
  }) {
    _value;
    return ZfaIdempotencyRecord.fromTrusted(
      key: key == null ? _value.key : key as String,
      fingerprint: fingerprint == null
          ? _value.fingerprint
          : fingerprint as String,
      result: _zorphyCopyWithIdentical(result, _sentinel)
          ? _value.result
          : result as String?,
      committed: committed == null ? _value.committed : committed as bool,
    );
  }
}

class ZfaIdempotencyRecordMockData {
  ZfaIdempotencyRecordMockData._();

  static ZfaIdempotencyRecord single({int seed = 0}) {
    return ZfaIdempotencyRecord.fromTrusted(
      key: 'key-${seed}',
      fingerprint: 'fingerprint-${seed}',
      result: 'result-${seed}',
      committed: seed.isEven,
    );
  }

  static List<ZfaIdempotencyRecord> list({int count = 10}) {
    return List<ZfaIdempotencyRecord>.generate(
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

/// Typed lenses over [ZfaIdempotencyRecord] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaIdempotencyRecord.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaIdempotencyRecordLenses {
  const ZfaIdempotencyRecordLenses();

  ZorphyLens<ZfaIdempotencyRecord, String> get key =>
      const ZorphyLens<ZfaIdempotencyRecord, String>(
        path: '/key',
        get: _getKey,
        set: _setKey,
      );

  static String _getKey(ZfaIdempotencyRecord root) => root.key;

  static ZfaIdempotencyRecord _setKey(
    ZfaIdempotencyRecord root,
    String value,
  ) => root.copyWith(key: value);

  ZorphyLens<ZfaIdempotencyRecord, String> get fingerprint =>
      const ZorphyLens<ZfaIdempotencyRecord, String>(
        path: '/fingerprint',
        get: _getFingerprint,
        set: _setFingerprint,
      );

  static String _getFingerprint(ZfaIdempotencyRecord root) => root.fingerprint;

  static ZfaIdempotencyRecord _setFingerprint(
    ZfaIdempotencyRecord root,
    String value,
  ) => root.copyWith(fingerprint: value);

  ZorphyLens<ZfaIdempotencyRecord, String?> get result =>
      const ZorphyLens<ZfaIdempotencyRecord, String?>(
        path: '/result',
        get: _getResult,
        set: _setResult,
      );

  static String? _getResult(ZfaIdempotencyRecord root) => root.result;

  static ZfaIdempotencyRecord _setResult(
    ZfaIdempotencyRecord root,
    String? value,
  ) => root.copyWith(result: value);

  ZorphyLens<ZfaIdempotencyRecord, bool> get committed =>
      const ZorphyLens<ZfaIdempotencyRecord, bool>(
        path: '/committed',
        get: _getCommitted,
        set: _setCommitted,
      );

  static bool _getCommitted(ZfaIdempotencyRecord root) => root.committed;

  static ZfaIdempotencyRecord _setCommitted(
    ZfaIdempotencyRecord root,
    bool value,
  ) => root.copyWith(committed: value);
}

/// Typed field descriptors over [ZfaIdempotencyRecord] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaIdempotencyRecordFields.all`.
abstract final class ZfaIdempotencyRecordFields {
  static const ZorphyField<ZfaIdempotencyRecord, String> key =
      ZorphyField<ZfaIdempotencyRecord, String>(
        name: 'key',
        jsonKey: 'key',
        pointer: '/key',
        get: _getKey,
        set: _setKey,
      );

  static const ZorphyField<ZfaIdempotencyRecord, String> fingerprint =
      ZorphyField<ZfaIdempotencyRecord, String>(
        name: 'fingerprint',
        jsonKey: 'fingerprint',
        pointer: '/fingerprint',
        get: _getFingerprint,
        set: _setFingerprint,
      );

  static const ZorphyField<ZfaIdempotencyRecord, String?> result =
      ZorphyField<ZfaIdempotencyRecord, String?>(
        name: 'result',
        jsonKey: 'result',
        pointer: '/result',
        get: _getResult,
        set: _setResult,
      );

  static const ZorphyField<ZfaIdempotencyRecord, bool> committed =
      ZorphyField<ZfaIdempotencyRecord, bool>(
        name: 'committed',
        jsonKey: 'committed',
        pointer: '/committed',
        get: _getCommitted,
        set: _setCommitted,
      );

  static final List<ZorphyField<ZfaIdempotencyRecord, Object?>> all =
      List.unmodifiable([
        key.asObject,
        fingerprint.asObject,
        result.asObject,
        committed.asObject,
      ]);

  static String _getKey(ZfaIdempotencyRecord root) => root.key;

  static ZfaIdempotencyRecord _setKey(
    ZfaIdempotencyRecord root,
    String value,
  ) => root.copyWith(key: value);

  static String _getFingerprint(ZfaIdempotencyRecord root) => root.fingerprint;

  static ZfaIdempotencyRecord _setFingerprint(
    ZfaIdempotencyRecord root,
    String value,
  ) => root.copyWith(fingerprint: value);

  static String? _getResult(ZfaIdempotencyRecord root) => root.result;

  static ZfaIdempotencyRecord _setResult(
    ZfaIdempotencyRecord root,
    String? value,
  ) => root.copyWith(result: value);

  static bool _getCommitted(ZfaIdempotencyRecord root) => root.committed;

  static ZfaIdempotencyRecord _setCommitted(
    ZfaIdempotencyRecord root,
    bool value,
  ) => root.copyWith(committed: value);
}
