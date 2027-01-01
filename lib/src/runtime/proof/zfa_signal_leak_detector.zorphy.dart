// dart format width=80
part of 'zfa_signal_leak_detector.dart';

// ignore_for_file: type=lint
final class ZfaLeakReport
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaLeakReport({required this.watchedCount, required this.retained});

  ZfaLeakReport.fromTrusted({
    required this.watchedCount,
    required List<int> retained,
  }) : retained = List<int>.unmodifiable(retained);

  final int watchedCount;

  final List<int> retained;

  static const ZfaLeakReportLenses lenses = ZfaLeakReportLenses();

  static const ZorphyValueDescriptor<ZfaLeakReport> descriptor =
      _ZfaLeakReportDescriptor._();

  static const String watchedCountPointer = '/watchedCount';

  static const String retainedPointer = '/retained';

  ZfaLeakReportCopyWith get copyWith => _ZfaLeakReportCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaLeakReport &&
        this.watchedCount == other.watchedCount &&
        ZorphyCollections.equals(this.retained, other.retained);
  }

  @override
  int get hashCode =>
      Object.hashAll([watchedCount, ZorphyCollections.hash(retained)]);

  @override
  String toString() =>
      'ZfaLeakReport(watchedCount: ${watchedCount}, retained: ${retained})';

  static ZorphyBoundaryResult<ZfaLeakReport> fromWire(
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
      return BoundaryErr<ZfaLeakReport>(
        targetType: 'ZfaLeakReport',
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
        if (!<String>{'watchedCount', 'retained'}.contains(key)) {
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
    final Object? raw_watchedCount = rawMap['watchedCount'];
    final int? _watchedCount = _boundaryAs<int>(
      raw_watchedCount,
      watchedCountPointer,
      violations,
    );
    final Object? raw_retained = rawMap['retained'];
    List<int>? _retained;
    final list_retained = _boundaryList(
      raw_retained,
      retainedPointer,
      violations,
    );
    if (list_retained != null) {
      final decoded_retained = <int>[];
      for (var i = 0; i < list_retained.length; i++) {
        final path_retained = retainedPointer + '[$i]';
        final element_retained = _boundaryAs<int>(
          list_retained[i],
          path_retained,
          violations,
        );
        if (element_retained != null) {
          decoded_retained.add(element_retained);
        }
      }
      _retained = decoded_retained;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaLeakReport>(
        targetType: 'ZfaLeakReport',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaLeakReport>(
      ZfaLeakReport.fromTrusted(
        watchedCount: _watchedCount!,
        retained: _retained!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaLeakReport',
      );
    }
    final map = <String, Object?>{};
    map['watchedCount'] = this.watchedCount;
    map['retained'] = this.retained;
    return map;
  }

  static ZorphyBoundaryResult<ZfaLeakReport> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaLeakReport.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaLeakReport].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaLeakReport, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      watchedCountPointer => ZorphyLens<ZfaLeakReport, Object?>(
        path: watchedCountPointer,
        get: (root) => root.watchedCount,
        set: (root, value) => root.copyWith(watchedCount: value as int),
      ),
      retainedPointer => ZorphyLens<ZfaLeakReport, Object?>(
        path: retainedPointer,
        get: (root) => root.retained,
        set: (root, value) => root.copyWith(retained: value as List<int>),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaLeakReportCopyWith {
  ZfaLeakReport call({int? watchedCount, List<int>? retained});
}

final class _ZfaLeakReportCopyWith implements ZfaLeakReportCopyWith {
  const _ZfaLeakReportCopyWith(this._value);

  final ZfaLeakReport _value;

  @override
  ZfaLeakReport call({Object? watchedCount, Object? retained}) {
    _value;
    return ZfaLeakReport.fromTrusted(
      watchedCount: watchedCount == null
          ? _value.watchedCount
          : watchedCount as int,
      retained: retained == null ? _value.retained : retained as List<int>,
    );
  }
}

class ZfaLeakReportMockData {
  ZfaLeakReportMockData._();

  static ZfaLeakReport single({int seed = 0, int depth = 0}) {
    return ZfaLeakReport.fromTrusted(
      watchedCount: seed % 97 + 177,
      retained: [seed % 97 + 484],
    );
  }

  static ZfaLeakReport? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaLeakReport> list({int count = 10}) {
    return List<ZfaLeakReport>.generate(count, (index) => single(seed: index));
  }
}

class ZfaLeakReportWireFixtures {
  ZfaLeakReportWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaLeakReportMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('watchedCount'));
    maps.add(Map<String, Object?>.of(base)..['watchedCount'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('retained'));
    maps.add(Map<String, Object?>.of(base)..['retained'] = 'not-a-list');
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

/// Typed lenses over [ZfaLeakReport] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaLeakReport.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaLeakReportLenses {
  const ZfaLeakReportLenses();

  ZorphyLens<ZfaLeakReport, int> get watchedCount =>
      const ZorphyLens<ZfaLeakReport, int>(
        path: ZfaLeakReport.watchedCountPointer,
        get: _getWatchedCount,
        set: _setWatchedCount,
      );

  static int _getWatchedCount(ZfaLeakReport root) => root.watchedCount;

  static ZfaLeakReport _setWatchedCount(ZfaLeakReport root, int value) =>
      root.copyWith(watchedCount: value);

  ZorphyLens<ZfaLeakReport, List<int>> get retained =>
      const ZorphyLens<ZfaLeakReport, List<int>>(
        path: ZfaLeakReport.retainedPointer,
        get: _getRetained,
        set: _setRetained,
      );

  static List<int> _getRetained(ZfaLeakReport root) => root.retained;

  static ZfaLeakReport _setRetained(ZfaLeakReport root, List<int> value) =>
      root.copyWith(retained: value);
}

/// Typed field descriptors over [ZfaLeakReport] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaLeakReportFields.all`.
abstract final class ZfaLeakReportFields {
  static const ZorphyField<ZfaLeakReport, int> watchedCount =
      ZorphyField<ZfaLeakReport, int>(
        name: 'watchedCount',
        jsonKey: 'watchedCount',
        pointer: ZfaLeakReport.watchedCountPointer,
        get: _getWatchedCount,
        set: _setWatchedCount,
      );

  static const ZorphyField<ZfaLeakReport, List<int>> retained =
      ZorphyField<ZfaLeakReport, List<int>>(
        name: 'retained',
        jsonKey: 'retained',
        pointer: ZfaLeakReport.retainedPointer,
        get: _getRetained,
        set: _setRetained,
      );

  static final List<ZorphyField<ZfaLeakReport, Object?>> all =
      List.unmodifiable([watchedCount.asObject, retained.asObject]);

  static int _getWatchedCount(ZfaLeakReport root) => root.watchedCount;

  static ZfaLeakReport _setWatchedCount(ZfaLeakReport root, int value) =>
      root.copyWith(watchedCount: value);

  static List<int> _getRetained(ZfaLeakReport root) => root.retained;

  static ZfaLeakReport _setRetained(ZfaLeakReport root, List<int> value) =>
      root.copyWith(retained: value);
}

/// The reflection-free value descriptor for [ZfaLeakReport] (arrrrny/zorphy#1167).
final class _ZfaLeakReportDescriptor
    implements ZorphyValueDescriptor<ZfaLeakReport> {
  const _ZfaLeakReportDescriptor._();

  static final List<ZorphyDescriptorField<ZfaLeakReport, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaLeakReport, Object?>(
      'watchedCount',
      (entity) => entity.watchedCount,
      (entity, value) => entity.copyWith(watchedCount: value as int),
    )),
    (ZorphyDescriptorField<ZfaLeakReport, Object?>(
      'retained',
      (entity) => entity.retained,
      (entity, value) => entity.copyWith(retained: value as List<int>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaLeakReport.watchedCountPointer,
    ZfaLeakReport.retainedPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaLeakReport.watchedCountPointer,
    ZfaLeakReport.retainedPointer,
  ];

  String get typeName {
    return 'ZfaLeakReport';
  }

  List<ZorphyDescriptorField<ZfaLeakReport, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaLeakReport, Object?>(
        'watchedCount',
        (entity) => entity.watchedCount,
        (entity, value) => entity.copyWith(watchedCount: value as int),
      ),
      ZorphyDescriptorField<ZfaLeakReport, Object?>(
        'retained',
        (entity) => entity.retained,
        (entity, value) => entity.copyWith(retained: value as List<int>),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaLeakReport entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaLeakReport> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaLeakReport.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaLeakReport, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaLeakReport, Object?>? _descriptorByPointer(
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
