// dart format width=80
part of 'zfa_pool.dart';

// ignore_for_file: type=lint
final class ZfaPoolStats
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaPoolStats({
    required this.allocated,
    required this.available,
    required this.queued,
    required this.maxAllocated,
  });

  const ZfaPoolStats.fromTrusted({
    required this.allocated,
    required this.available,
    required this.queued,
    required this.maxAllocated,
  });

  final int allocated;

  final int available;

  final int queued;

  final int maxAllocated;

  static const ZfaPoolStatsLenses lenses = ZfaPoolStatsLenses();

  static const ZorphyValueDescriptor<ZfaPoolStats> descriptor =
      _ZfaPoolStatsDescriptor._();

  static const String allocatedPointer = '/allocated';

  static const String availablePointer = '/available';

  static const String queuedPointer = '/queued';

  static const String maxAllocatedPointer = '/maxAllocated';

  ZfaPoolStatsCopyWith get copyWith => _ZfaPoolStatsCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaPoolStats &&
        this.allocated == other.allocated &&
        this.available == other.available &&
        this.queued == other.queued &&
        this.maxAllocated == other.maxAllocated;
  }

  @override
  int get hashCode =>
      Object.hashAll([allocated, available, queued, maxAllocated]);

  @override
  String toString() =>
      'ZfaPoolStats(allocated: ${allocated}, available: ${available}, queued: ${queued}, maxAllocated: ${maxAllocated})';

  static ZorphyBoundaryResult<ZfaPoolStats> fromWire(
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
      return BoundaryErr<ZfaPoolStats>(
        targetType: 'ZfaPoolStats',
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
          'allocated',
          'available',
          'queued',
          'maxAllocated',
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
    final Object? raw_allocated = rawMap['allocated'];
    final int? _allocated = _boundaryAs<int>(
      raw_allocated,
      allocatedPointer,
      violations,
    );
    final Object? raw_available = rawMap['available'];
    final int? _available = _boundaryAs<int>(
      raw_available,
      availablePointer,
      violations,
    );
    final Object? raw_queued = rawMap['queued'];
    final int? _queued = _boundaryAs<int>(
      raw_queued,
      queuedPointer,
      violations,
    );
    final Object? raw_maxAllocated = rawMap['maxAllocated'];
    final int? _maxAllocated = _boundaryAs<int>(
      raw_maxAllocated,
      maxAllocatedPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaPoolStats>(
        targetType: 'ZfaPoolStats',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaPoolStats>(
      ZfaPoolStats.fromTrusted(
        allocated: _allocated!,
        available: _available!,
        queued: _queued!,
        maxAllocated: _maxAllocated!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaPoolStats',
      );
    }
    final map = <String, Object?>{};
    map['allocated'] = this.allocated;
    map['available'] = this.available;
    map['queued'] = this.queued;
    map['maxAllocated'] = this.maxAllocated;
    return map;
  }

  static ZorphyBoundaryResult<ZfaPoolStats> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaPoolStats.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaPoolStats].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaPoolStats, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      allocatedPointer => ZorphyLens<ZfaPoolStats, Object?>(
        path: allocatedPointer,
        get: (root) => root.allocated,
        set: (root, value) => root.copyWith(allocated: value as int),
      ),
      availablePointer => ZorphyLens<ZfaPoolStats, Object?>(
        path: availablePointer,
        get: (root) => root.available,
        set: (root, value) => root.copyWith(available: value as int),
      ),
      queuedPointer => ZorphyLens<ZfaPoolStats, Object?>(
        path: queuedPointer,
        get: (root) => root.queued,
        set: (root, value) => root.copyWith(queued: value as int),
      ),
      maxAllocatedPointer => ZorphyLens<ZfaPoolStats, Object?>(
        path: maxAllocatedPointer,
        get: (root) => root.maxAllocated,
        set: (root, value) => root.copyWith(maxAllocated: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaPoolStatsCopyWith {
  ZfaPoolStats call({
    int? allocated,
    int? available,
    int? queued,
    int? maxAllocated,
  });
}

final class _ZfaPoolStatsCopyWith implements ZfaPoolStatsCopyWith {
  const _ZfaPoolStatsCopyWith(this._value);

  final ZfaPoolStats _value;

  @override
  ZfaPoolStats call({
    Object? allocated,
    Object? available,
    Object? queued,
    Object? maxAllocated,
  }) {
    _value;
    return ZfaPoolStats.fromTrusted(
      allocated: allocated == null ? _value.allocated : allocated as int,
      available: available == null ? _value.available : available as int,
      queued: queued == null ? _value.queued : queued as int,
      maxAllocated: maxAllocated == null
          ? _value.maxAllocated
          : maxAllocated as int,
    );
  }
}

class ZfaPoolStatsMockData {
  ZfaPoolStatsMockData._();

  static ZfaPoolStats single({int seed = 0, int depth = 0}) {
    return ZfaPoolStats.fromTrusted(
      allocated: seed % 97 + 87,
      available: seed % 97 + 409,
      queued: seed % 97 + 579,
      maxAllocated: seed % 97 + 771,
    );
  }

  static ZfaPoolStats? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaPoolStats> list({int count = 10}) {
    return List<ZfaPoolStats>.generate(count, (index) => single(seed: index));
  }
}

class ZfaPoolStatsWireFixtures {
  ZfaPoolStatsWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaPoolStatsMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('allocated'));
    maps.add(Map<String, Object?>.of(base)..['allocated'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('available'));
    maps.add(Map<String, Object?>.of(base)..['available'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('queued'));
    maps.add(Map<String, Object?>.of(base)..['queued'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('maxAllocated'));
    maps.add(Map<String, Object?>.of(base)..['maxAllocated'] = 'not-an-int');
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

/// Typed lenses over [ZfaPoolStats] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaPoolStats.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaPoolStatsLenses {
  const ZfaPoolStatsLenses();

  ZorphyLens<ZfaPoolStats, int> get allocated =>
      const ZorphyLens<ZfaPoolStats, int>(
        path: ZfaPoolStats.allocatedPointer,
        get: _getAllocated,
        set: _setAllocated,
      );

  static int _getAllocated(ZfaPoolStats root) => root.allocated;

  static ZfaPoolStats _setAllocated(ZfaPoolStats root, int value) =>
      root.copyWith(allocated: value);

  ZorphyLens<ZfaPoolStats, int> get available =>
      const ZorphyLens<ZfaPoolStats, int>(
        path: ZfaPoolStats.availablePointer,
        get: _getAvailable,
        set: _setAvailable,
      );

  static int _getAvailable(ZfaPoolStats root) => root.available;

  static ZfaPoolStats _setAvailable(ZfaPoolStats root, int value) =>
      root.copyWith(available: value);

  ZorphyLens<ZfaPoolStats, int> get queued =>
      const ZorphyLens<ZfaPoolStats, int>(
        path: ZfaPoolStats.queuedPointer,
        get: _getQueued,
        set: _setQueued,
      );

  static int _getQueued(ZfaPoolStats root) => root.queued;

  static ZfaPoolStats _setQueued(ZfaPoolStats root, int value) =>
      root.copyWith(queued: value);

  ZorphyLens<ZfaPoolStats, int> get maxAllocated =>
      const ZorphyLens<ZfaPoolStats, int>(
        path: ZfaPoolStats.maxAllocatedPointer,
        get: _getMaxAllocated,
        set: _setMaxAllocated,
      );

  static int _getMaxAllocated(ZfaPoolStats root) => root.maxAllocated;

  static ZfaPoolStats _setMaxAllocated(ZfaPoolStats root, int value) =>
      root.copyWith(maxAllocated: value);
}

/// Typed field descriptors over [ZfaPoolStats] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaPoolStatsFields.all`.
abstract final class ZfaPoolStatsFields {
  static const ZorphyField<ZfaPoolStats, int> allocated =
      ZorphyField<ZfaPoolStats, int>(
        name: 'allocated',
        jsonKey: 'allocated',
        pointer: ZfaPoolStats.allocatedPointer,
        get: _getAllocated,
        set: _setAllocated,
      );

  static const ZorphyField<ZfaPoolStats, int> available =
      ZorphyField<ZfaPoolStats, int>(
        name: 'available',
        jsonKey: 'available',
        pointer: ZfaPoolStats.availablePointer,
        get: _getAvailable,
        set: _setAvailable,
      );

  static const ZorphyField<ZfaPoolStats, int> queued =
      ZorphyField<ZfaPoolStats, int>(
        name: 'queued',
        jsonKey: 'queued',
        pointer: ZfaPoolStats.queuedPointer,
        get: _getQueued,
        set: _setQueued,
      );

  static const ZorphyField<ZfaPoolStats, int> maxAllocated =
      ZorphyField<ZfaPoolStats, int>(
        name: 'maxAllocated',
        jsonKey: 'maxAllocated',
        pointer: ZfaPoolStats.maxAllocatedPointer,
        get: _getMaxAllocated,
        set: _setMaxAllocated,
      );

  static final List<ZorphyField<ZfaPoolStats, Object?>> all = List.unmodifiable(
    [
      allocated.asObject,
      available.asObject,
      queued.asObject,
      maxAllocated.asObject,
    ],
  );

  static int _getAllocated(ZfaPoolStats root) => root.allocated;

  static ZfaPoolStats _setAllocated(ZfaPoolStats root, int value) =>
      root.copyWith(allocated: value);

  static int _getAvailable(ZfaPoolStats root) => root.available;

  static ZfaPoolStats _setAvailable(ZfaPoolStats root, int value) =>
      root.copyWith(available: value);

  static int _getQueued(ZfaPoolStats root) => root.queued;

  static ZfaPoolStats _setQueued(ZfaPoolStats root, int value) =>
      root.copyWith(queued: value);

  static int _getMaxAllocated(ZfaPoolStats root) => root.maxAllocated;

  static ZfaPoolStats _setMaxAllocated(ZfaPoolStats root, int value) =>
      root.copyWith(maxAllocated: value);
}

/// The reflection-free value descriptor for [ZfaPoolStats] (arrrrny/zorphy#1167).
final class _ZfaPoolStatsDescriptor
    implements ZorphyValueDescriptor<ZfaPoolStats> {
  const _ZfaPoolStatsDescriptor._();

  static final List<ZorphyDescriptorField<ZfaPoolStats, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaPoolStats, Object?>(
      'allocated',
      (entity) => entity.allocated,
      (entity, value) => entity.copyWith(allocated: value as int),
    )),
    (ZorphyDescriptorField<ZfaPoolStats, Object?>(
      'available',
      (entity) => entity.available,
      (entity, value) => entity.copyWith(available: value as int),
    )),
    (ZorphyDescriptorField<ZfaPoolStats, Object?>(
      'queued',
      (entity) => entity.queued,
      (entity, value) => entity.copyWith(queued: value as int),
    )),
    (ZorphyDescriptorField<ZfaPoolStats, Object?>(
      'maxAllocated',
      (entity) => entity.maxAllocated,
      (entity, value) => entity.copyWith(maxAllocated: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaPoolStats.allocatedPointer,
    ZfaPoolStats.availablePointer,
    ZfaPoolStats.queuedPointer,
    ZfaPoolStats.maxAllocatedPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaPoolStats.allocatedPointer,
    ZfaPoolStats.availablePointer,
    ZfaPoolStats.queuedPointer,
    ZfaPoolStats.maxAllocatedPointer,
  ];

  String get typeName {
    return 'ZfaPoolStats';
  }

  List<ZorphyDescriptorField<ZfaPoolStats, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaPoolStats, Object?>(
        'allocated',
        (entity) => entity.allocated,
        (entity, value) => entity.copyWith(allocated: value as int),
      ),
      ZorphyDescriptorField<ZfaPoolStats, Object?>(
        'available',
        (entity) => entity.available,
        (entity, value) => entity.copyWith(available: value as int),
      ),
      ZorphyDescriptorField<ZfaPoolStats, Object?>(
        'queued',
        (entity) => entity.queued,
        (entity, value) => entity.copyWith(queued: value as int),
      ),
      ZorphyDescriptorField<ZfaPoolStats, Object?>(
        'maxAllocated',
        (entity) => entity.maxAllocated,
        (entity, value) => entity.copyWith(maxAllocated: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaPoolStats entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaPoolStats> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaPoolStats.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaPoolStats, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaPoolStats, Object?>? _descriptorByPointer(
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
