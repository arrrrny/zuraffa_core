// dart format width=80
part of 'zfa_boundary_fuzz_runner.dart';

// ignore_for_file: type=lint
final class ZfaFuzzCase implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaFuzzCase({
    required this.id,
    required this.pointer,
    required this.category,
    required this.wire,
    required this.corpusIndex,
  });

  ZfaFuzzCase.fromTrusted({
    required this.id,
    required this.pointer,
    required this.category,
    required Map<String, Object?> wire,
    required this.corpusIndex,
  }) : wire = Map<String, Object?>.unmodifiable(wire);

  final String id;

  final String pointer;

  final String category;

  final Map<String, Object?> wire;

  final int corpusIndex;

  static const ZfaFuzzCaseLenses lenses = ZfaFuzzCaseLenses();

  static const ZorphyValueDescriptor<ZfaFuzzCase> descriptor =
      _ZfaFuzzCaseDescriptor._();

  static const String idPointer = '/id';

  static const String pointerPointer = '/pointer';

  static const String categoryPointer = '/category';

  static const String wirePointer = '/wire';

  static const String corpusIndexPointer = '/corpusIndex';

  ZfaFuzzCaseCopyWith get copyWith => _ZfaFuzzCaseCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaFuzzCase &&
        this.id == other.id &&
        this.pointer == other.pointer &&
        this.category == other.category &&
        ZorphyCollections.equals(this.wire, other.wire) &&
        this.corpusIndex == other.corpusIndex;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    pointer,
    category,
    ZorphyCollections.hash(wire),
    corpusIndex,
  ]);

  @override
  String toString() =>
      'ZfaFuzzCase(id: ${id}, pointer: ${pointer}, category: ${category}, wire: ${wire}, corpusIndex: ${corpusIndex})';

  static ZorphyBoundaryResult<ZfaFuzzCase> fromWire(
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
      return BoundaryErr<ZfaFuzzCase>(
        targetType: 'ZfaFuzzCase',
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
          'id',
          'pointer',
          'category',
          'wire',
          'corpusIndex',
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
    final Object? raw_id = rawMap['id'];
    final String? _id = _boundaryAs<String>(raw_id, idPointer, violations);
    final Object? raw_pointer = rawMap['pointer'];
    final String? _pointer = _boundaryAs<String>(
      raw_pointer,
      pointerPointer,
      violations,
    );
    final Object? raw_category = rawMap['category'];
    final String? _category = _boundaryAs<String>(
      raw_category,
      categoryPointer,
      violations,
    );
    final Object? raw_wire = rawMap['wire'];
    Map<String, Object?>? _wire;
    final map_wire = _boundaryObject(raw_wire, wirePointer, violations);
    if (map_wire != null) {
      final decoded_wire = <String, Object?>{};
      for (final entry in map_wire.entries) {
        final path_wire =
            wirePointer + '/' + ZorphyPatchWire.pointerToken(entry.key);
        if (map_wire[entry.key] == null) {
          decoded_wire[entry.key] = null;
        } else {
          final element_wire = _boundaryAs<Object?>(
            map_wire[entry.key],
            path_wire,
            violations,
          );
          if (element_wire != null) {
            decoded_wire[entry.key] = element_wire;
          }
        }
      }
      _wire = decoded_wire;
    }
    final Object? raw_corpusIndex = rawMap['corpusIndex'];
    final int? _corpusIndex = _boundaryAs<int>(
      raw_corpusIndex,
      corpusIndexPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaFuzzCase>(
        targetType: 'ZfaFuzzCase',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaFuzzCase>(
      ZfaFuzzCase.fromTrusted(
        id: _id!,
        pointer: _pointer!,
        category: _category!,
        wire: _wire!,
        corpusIndex: _corpusIndex!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaFuzzCase',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['pointer'] = this.pointer;
    map['category'] = this.category;
    map['wire'] = this.wire;
    map['corpusIndex'] = this.corpusIndex;
    return map;
  }

  static ZorphyBoundaryResult<ZfaFuzzCase> fromJson(Map<String, dynamic> json) {
    return ZfaFuzzCase.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaFuzzCase].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaFuzzCase, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<ZfaFuzzCase, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      pointerPointer => ZorphyLens<ZfaFuzzCase, Object?>(
        path: pointerPointer,
        get: (root) => root.pointer,
        set: (root, value) => root.copyWith(pointer: value as String),
      ),
      categoryPointer => ZorphyLens<ZfaFuzzCase, Object?>(
        path: categoryPointer,
        get: (root) => root.category,
        set: (root, value) => root.copyWith(category: value as String),
      ),
      wirePointer => ZorphyLens<ZfaFuzzCase, Object?>(
        path: wirePointer,
        get: (root) => root.wire,
        set: (root, value) =>
            root.copyWith(wire: value as Map<String, Object?>),
      ),
      corpusIndexPointer => ZorphyLens<ZfaFuzzCase, Object?>(
        path: corpusIndexPointer,
        get: (root) => root.corpusIndex,
        set: (root, value) => root.copyWith(corpusIndex: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaFuzzCaseCopyWith {
  ZfaFuzzCase call({
    String? id,
    String? pointer,
    String? category,
    Map<String, Object?>? wire,
    int? corpusIndex,
  });
}

final class _ZfaFuzzCaseCopyWith implements ZfaFuzzCaseCopyWith {
  const _ZfaFuzzCaseCopyWith(this._value);

  final ZfaFuzzCase _value;

  @override
  ZfaFuzzCase call({
    Object? id,
    Object? pointer,
    Object? category,
    Object? wire,
    Object? corpusIndex,
  }) {
    _value;
    return ZfaFuzzCase.fromTrusted(
      id: id == null ? _value.id : id as String,
      pointer: pointer == null ? _value.pointer : pointer as String,
      category: category == null ? _value.category : category as String,
      wire: wire == null ? _value.wire : wire as Map<String, Object?>,
      corpusIndex: corpusIndex == null
          ? _value.corpusIndex
          : corpusIndex as int,
    );
  }
}

class ZfaFuzzCaseMockData {
  ZfaFuzzCaseMockData._();

  static ZfaFuzzCase single({int seed = 0, int depth = 0}) {
    return ZfaFuzzCase.fromTrusted(
      id: 'id-${seed}',
      pointer: 'pointer-${seed}',
      category: 'category-${seed}',
      wire: {},
      corpusIndex: seed % 97 + 922,
    );
  }

  static ZfaFuzzCase? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaFuzzCase> list({int count = 10}) {
    return List<ZfaFuzzCase>.generate(count, (index) => single(seed: index));
  }
}

class ZfaFuzzCaseWireFixtures {
  ZfaFuzzCaseWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaFuzzCaseMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('pointer'));
    maps.add(Map<String, Object?>.of(base)..['pointer'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('category'));
    maps.add(Map<String, Object?>.of(base)..['category'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('wire'));
    maps.add(Map<String, Object?>.of(base)..['wire'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..remove('corpusIndex'));
    maps.add(Map<String, Object?>.of(base)..['corpusIndex'] = 'not-an-int');
    return maps;
  }
}

final class ZfaFuzzOutcome
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaFuzzOutcome({required this.probe, required this.refused});

  const ZfaFuzzOutcome.fromTrusted({
    required this.probe,
    required this.refused,
  });

  final ZfaFuzzCase probe;

  final bool refused;

  static const ZfaFuzzOutcomeLenses lenses = ZfaFuzzOutcomeLenses();

  static const ZorphyValueDescriptor<ZfaFuzzOutcome> descriptor =
      _ZfaFuzzOutcomeDescriptor._();

  static const String probePointer = '/probe';

  static const String refusedPointer = '/refused';

  ZfaFuzzOutcomeCopyWith get copyWith => _ZfaFuzzOutcomeCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaFuzzOutcome &&
        this.probe == other.probe &&
        this.refused == other.refused;
  }

  @override
  int get hashCode => Object.hashAll([probe, refused]);

  @override
  String toString() => 'ZfaFuzzOutcome(probe: ${probe}, refused: ${refused})';

  static ZorphyBoundaryResult<ZfaFuzzOutcome> fromWire(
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
      return BoundaryErr<ZfaFuzzOutcome>(
        targetType: 'ZfaFuzzOutcome',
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
        if (!<String>{'probe', 'refused'}.contains(key)) {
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
    final Object? raw_probe = rawMap['probe'];
    ZfaFuzzCase? _probe;
    final map_probe = _boundaryObject(raw_probe, probePointer, violations);
    if (map_probe != null) {
      ZfaFuzzCase.fromWire(
        map_probe,
        mode: mode,
        depth: depth + 1,
        maxDepth: maxDepth,
      ).fold(
        (value) {
          _probe = value;
        },
        (error) =>
            violations.addAll(_boundaryPrefix(error.violations, probePointer)),
      );
    }
    final Object? raw_refused = rawMap['refused'];
    final bool? _refused = _boundaryAs<bool>(
      raw_refused,
      refusedPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaFuzzOutcome>(
        targetType: 'ZfaFuzzOutcome',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaFuzzOutcome>(
      ZfaFuzzOutcome.fromTrusted(probe: _probe!, refused: _refused!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaFuzzOutcome',
      );
    }
    final map = <String, Object?>{};
    map['probe'] = this.probe.toWire(depth: depth + 1, maxDepth: maxDepth);
    map['refused'] = this.refused;
    return map;
  }

  static ZorphyBoundaryResult<ZfaFuzzOutcome> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaFuzzOutcome.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaFuzzOutcome].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaFuzzOutcome, Object?>? resolvePath(String pointer) {
    final separator = pointer.indexOf('/', 1);
    if (separator > 0) {
      final remainder = pointer.substring(separator);
      if (pointer.startsWith('/probe/')) {
        final nested = ZfaFuzzCase.resolvePath(remainder);
        if (nested == null) return null;
        return ZorphyLens<ZfaFuzzOutcome, ZfaFuzzCase>(
          path: probePointer,
          get: (root) => root.probe,
          set: (root, value) => root.copyWith(probe: value),
        ).then(nested);
      }
    }
    return switch (pointer) {
      probePointer => ZorphyLens<ZfaFuzzOutcome, Object?>(
        path: probePointer,
        get: (root) => root.probe,
        set: (root, value) => root.copyWith(probe: value as ZfaFuzzCase),
      ),
      refusedPointer => ZorphyLens<ZfaFuzzOutcome, Object?>(
        path: refusedPointer,
        get: (root) => root.refused,
        set: (root, value) => root.copyWith(refused: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaFuzzOutcomeCopyWith {
  ZfaFuzzOutcome call({ZfaFuzzCase? probe, bool? refused});
}

final class _ZfaFuzzOutcomeCopyWith implements ZfaFuzzOutcomeCopyWith {
  const _ZfaFuzzOutcomeCopyWith(this._value);

  final ZfaFuzzOutcome _value;

  @override
  ZfaFuzzOutcome call({Object? probe, Object? refused}) {
    _value;
    return ZfaFuzzOutcome.fromTrusted(
      probe: probe == null ? _value.probe : probe as ZfaFuzzCase,
      refused: refused == null ? _value.refused : refused as bool,
    );
  }
}

class ZfaFuzzOutcomeMockData {
  ZfaFuzzOutcomeMockData._();

  static ZfaFuzzOutcome single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'ZfaFuzzOutcomeMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return ZfaFuzzOutcome.fromTrusted(
      probe: ZfaFuzzCaseMockData.single(seed: seed, depth: depth + 1),
      refused: seed.isEven,
    );
  }

  static ZfaFuzzOutcome? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaFuzzOutcome> list({int count = 10}) {
    return List<ZfaFuzzOutcome>.generate(count, (index) => single(seed: index));
  }
}

class ZfaFuzzOutcomeWireFixtures {
  ZfaFuzzOutcomeWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaFuzzOutcomeMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('probe'));
    maps.add(Map<String, Object?>.of(base)..remove('refused'));
    maps.add(Map<String, Object?>.of(base)..['refused'] = 'not-a-bool');
    return maps;
  }
}

final class ZfaFuzzRejection
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaFuzzRejection({required this.index, required this.reason});

  const ZfaFuzzRejection.fromTrusted({
    required this.index,
    required this.reason,
  });

  final int index;

  final String reason;

  static const ZfaFuzzRejectionLenses lenses = ZfaFuzzRejectionLenses();

  static const ZorphyValueDescriptor<ZfaFuzzRejection> descriptor =
      _ZfaFuzzRejectionDescriptor._();

  static const String indexPointer = '/index';

  static const String reasonPointer = '/reason';

  ZfaFuzzRejectionCopyWith get copyWith => _ZfaFuzzRejectionCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaFuzzRejection &&
        this.index == other.index &&
        this.reason == other.reason;
  }

  @override
  int get hashCode => Object.hashAll([index, reason]);

  @override
  String toString() => 'ZfaFuzzRejection(index: ${index}, reason: ${reason})';

  static ZorphyBoundaryResult<ZfaFuzzRejection> fromWire(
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
      return BoundaryErr<ZfaFuzzRejection>(
        targetType: 'ZfaFuzzRejection',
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
        if (!<String>{'index', 'reason'}.contains(key)) {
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
    final Object? raw_index = rawMap['index'];
    final int? _index = _boundaryAs<int>(raw_index, indexPointer, violations);
    final Object? raw_reason = rawMap['reason'];
    final String? _reason = _boundaryAs<String>(
      raw_reason,
      reasonPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaFuzzRejection>(
        targetType: 'ZfaFuzzRejection',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaFuzzRejection>(
      ZfaFuzzRejection.fromTrusted(index: _index!, reason: _reason!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaFuzzRejection',
      );
    }
    final map = <String, Object?>{};
    map['index'] = this.index;
    map['reason'] = this.reason;
    return map;
  }

  static ZorphyBoundaryResult<ZfaFuzzRejection> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaFuzzRejection.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaFuzzRejection].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaFuzzRejection, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      indexPointer => ZorphyLens<ZfaFuzzRejection, Object?>(
        path: indexPointer,
        get: (root) => root.index,
        set: (root, value) => root.copyWith(index: value as int),
      ),
      reasonPointer => ZorphyLens<ZfaFuzzRejection, Object?>(
        path: reasonPointer,
        get: (root) => root.reason,
        set: (root, value) => root.copyWith(reason: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaFuzzRejectionCopyWith {
  ZfaFuzzRejection call({int? index, String? reason});
}

final class _ZfaFuzzRejectionCopyWith implements ZfaFuzzRejectionCopyWith {
  const _ZfaFuzzRejectionCopyWith(this._value);

  final ZfaFuzzRejection _value;

  @override
  ZfaFuzzRejection call({Object? index, Object? reason}) {
    _value;
    return ZfaFuzzRejection.fromTrusted(
      index: index == null ? _value.index : index as int,
      reason: reason == null ? _value.reason : reason as String,
    );
  }
}

class ZfaFuzzRejectionMockData {
  ZfaFuzzRejectionMockData._();

  static ZfaFuzzRejection single({int seed = 0, int depth = 0}) {
    return ZfaFuzzRejection.fromTrusted(
      index: seed % 97 + 66,
      reason: 'reason-${seed}',
    );
  }

  static ZfaFuzzRejection? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaFuzzRejection> list({int count = 10}) {
    return List<ZfaFuzzRejection>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaFuzzRejectionWireFixtures {
  ZfaFuzzRejectionWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaFuzzRejectionMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('index'));
    maps.add(Map<String, Object?>.of(base)..['index'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('reason'));
    maps.add(Map<String, Object?>.of(base)..['reason'] = 12345);
    return maps;
  }
}

final class ZfaFuzzReport
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaFuzzReport({
    required this.rows,
    required this.rejected,
    required this.corpusSize,
  });

  ZfaFuzzReport.fromTrusted({
    required List<ZfaFuzzOutcome> rows,
    required List<ZfaFuzzRejection> rejected,
    required this.corpusSize,
  }) : rows = List<ZfaFuzzOutcome>.unmodifiable(rows),
       rejected = List<ZfaFuzzRejection>.unmodifiable(rejected);

  final List<ZfaFuzzOutcome> rows;

  final List<ZfaFuzzRejection> rejected;

  final int corpusSize;

  static const ZfaFuzzReportLenses lenses = ZfaFuzzReportLenses();

  static const ZorphyValueDescriptor<ZfaFuzzReport> descriptor =
      _ZfaFuzzReportDescriptor._();

  static const String rowsPointer = '/rows';

  static const String rejectedPointer = '/rejected';

  static const String corpusSizePointer = '/corpusSize';

  ZfaFuzzReportCopyWith get copyWith => _ZfaFuzzReportCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaFuzzReport &&
        ZorphyCollections.equals(this.rows, other.rows) &&
        ZorphyCollections.equals(this.rejected, other.rejected) &&
        this.corpusSize == other.corpusSize;
  }

  @override
  int get hashCode => Object.hashAll([
    ZorphyCollections.hash(rows),
    ZorphyCollections.hash(rejected),
    corpusSize,
  ]);

  @override
  String toString() =>
      'ZfaFuzzReport(rows: ${rows}, rejected: ${rejected}, corpusSize: ${corpusSize})';

  static ZorphyBoundaryResult<ZfaFuzzReport> fromWire(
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
      return BoundaryErr<ZfaFuzzReport>(
        targetType: 'ZfaFuzzReport',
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
        if (!<String>{'rows', 'rejected', 'corpusSize'}.contains(key)) {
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
    final Object? raw_rows = rawMap['rows'];
    List<ZfaFuzzOutcome>? _rows;
    final list_rows = _boundaryList(raw_rows, rowsPointer, violations);
    if (list_rows != null) {
      final decoded_rows = <ZfaFuzzOutcome>[];
      for (var i = 0; i < list_rows.length; i++) {
        final path_rows = rowsPointer + '[$i]';
        final element_rows = _boundaryObject(
          list_rows[i],
          path_rows,
          violations,
        );
        if (element_rows != null) {
          ZfaFuzzOutcome.fromWire(
            element_rows,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_rows.add(value),
            (error) =>
                violations.addAll(_boundaryPrefix(error.violations, path_rows)),
          );
        }
      }
      _rows = decoded_rows;
    }
    final Object? raw_rejected = rawMap['rejected'];
    List<ZfaFuzzRejection>? _rejected;
    final list_rejected = _boundaryList(
      raw_rejected,
      rejectedPointer,
      violations,
    );
    if (list_rejected != null) {
      final decoded_rejected = <ZfaFuzzRejection>[];
      for (var i = 0; i < list_rejected.length; i++) {
        final path_rejected = rejectedPointer + '[$i]';
        final element_rejected = _boundaryObject(
          list_rejected[i],
          path_rejected,
          violations,
        );
        if (element_rejected != null) {
          ZfaFuzzRejection.fromWire(
            element_rejected,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_rejected.add(value),
            (error) => violations.addAll(
              _boundaryPrefix(error.violations, path_rejected),
            ),
          );
        }
      }
      _rejected = decoded_rejected;
    }
    final Object? raw_corpusSize = rawMap['corpusSize'];
    final int? _corpusSize = _boundaryAs<int>(
      raw_corpusSize,
      corpusSizePointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaFuzzReport>(
        targetType: 'ZfaFuzzReport',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaFuzzReport>(
      ZfaFuzzReport.fromTrusted(
        rows: _rows!,
        rejected: _rejected!,
        corpusSize: _corpusSize!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaFuzzReport',
      );
    }
    final map = <String, Object?>{};
    map['rows'] = this.rows
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    map['rejected'] = this.rejected
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    map['corpusSize'] = this.corpusSize;
    return map;
  }

  static ZorphyBoundaryResult<ZfaFuzzReport> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaFuzzReport.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaFuzzReport].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaFuzzReport, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      rowsPointer => ZorphyLens<ZfaFuzzReport, Object?>(
        path: rowsPointer,
        get: (root) => root.rows,
        set: (root, value) =>
            root.copyWith(rows: value as List<ZfaFuzzOutcome>),
      ),
      rejectedPointer => ZorphyLens<ZfaFuzzReport, Object?>(
        path: rejectedPointer,
        get: (root) => root.rejected,
        set: (root, value) =>
            root.copyWith(rejected: value as List<ZfaFuzzRejection>),
      ),
      corpusSizePointer => ZorphyLens<ZfaFuzzReport, Object?>(
        path: corpusSizePointer,
        get: (root) => root.corpusSize,
        set: (root, value) => root.copyWith(corpusSize: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaFuzzReportCopyWith {
  ZfaFuzzReport call({
    List<ZfaFuzzOutcome>? rows,
    List<ZfaFuzzRejection>? rejected,
    int? corpusSize,
  });
}

final class _ZfaFuzzReportCopyWith implements ZfaFuzzReportCopyWith {
  const _ZfaFuzzReportCopyWith(this._value);

  final ZfaFuzzReport _value;

  @override
  ZfaFuzzReport call({Object? rows, Object? rejected, Object? corpusSize}) {
    _value;
    return ZfaFuzzReport.fromTrusted(
      rows: rows == null ? _value.rows : rows as List<ZfaFuzzOutcome>,
      rejected: rejected == null
          ? _value.rejected
          : rejected as List<ZfaFuzzRejection>,
      corpusSize: corpusSize == null ? _value.corpusSize : corpusSize as int,
    );
  }
}

class ZfaFuzzReportMockData {
  ZfaFuzzReportMockData._();

  static ZfaFuzzReport single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'ZfaFuzzReportMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return ZfaFuzzReport.fromTrusted(
      rows: [?ZfaFuzzOutcomeMockData.maybeSingle(seed: seed, depth: depth + 1)],
      rejected: [
        ?ZfaFuzzRejectionMockData.maybeSingle(seed: seed, depth: depth + 1),
      ],
      corpusSize: seed % 97 + 329,
    );
  }

  static ZfaFuzzReport? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaFuzzReport> list({int count = 10}) {
    return List<ZfaFuzzReport>.generate(count, (index) => single(seed: index));
  }
}

class ZfaFuzzReportWireFixtures {
  ZfaFuzzReportWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaFuzzReportMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('rows'));
    maps.add(Map<String, Object?>.of(base)..['rows'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('rejected'));
    maps.add(Map<String, Object?>.of(base)..['rejected'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('corpusSize'));
    maps.add(Map<String, Object?>.of(base)..['corpusSize'] = 'not-an-int');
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

/// Typed lenses over [ZfaFuzzCase] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaFuzzCase.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaFuzzCaseLenses {
  const ZfaFuzzCaseLenses();

  ZorphyLens<ZfaFuzzCase, String> get id =>
      const ZorphyLens<ZfaFuzzCase, String>(
        path: ZfaFuzzCase.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(ZfaFuzzCase root) => root.id;

  static ZfaFuzzCase _setId(ZfaFuzzCase root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<ZfaFuzzCase, String> get pointer =>
      const ZorphyLens<ZfaFuzzCase, String>(
        path: ZfaFuzzCase.pointerPointer,
        get: _getPointer,
        set: _setPointer,
      );

  static String _getPointer(ZfaFuzzCase root) => root.pointer;

  static ZfaFuzzCase _setPointer(ZfaFuzzCase root, String value) =>
      root.copyWith(pointer: value);

  ZorphyLens<ZfaFuzzCase, String> get category =>
      const ZorphyLens<ZfaFuzzCase, String>(
        path: ZfaFuzzCase.categoryPointer,
        get: _getCategory,
        set: _setCategory,
      );

  static String _getCategory(ZfaFuzzCase root) => root.category;

  static ZfaFuzzCase _setCategory(ZfaFuzzCase root, String value) =>
      root.copyWith(category: value);

  ZorphyLens<ZfaFuzzCase, Map<String, Object?>> get wire =>
      const ZorphyLens<ZfaFuzzCase, Map<String, Object?>>(
        path: ZfaFuzzCase.wirePointer,
        get: _getWire,
        set: _setWire,
      );

  static Map<String, Object?> _getWire(ZfaFuzzCase root) => root.wire;

  static ZfaFuzzCase _setWire(ZfaFuzzCase root, Map<String, Object?> value) =>
      root.copyWith(wire: value);

  ZorphyLens<ZfaFuzzCase, int> get corpusIndex =>
      const ZorphyLens<ZfaFuzzCase, int>(
        path: ZfaFuzzCase.corpusIndexPointer,
        get: _getCorpusIndex,
        set: _setCorpusIndex,
      );

  static int _getCorpusIndex(ZfaFuzzCase root) => root.corpusIndex;

  static ZfaFuzzCase _setCorpusIndex(ZfaFuzzCase root, int value) =>
      root.copyWith(corpusIndex: value);
}

/// Typed lenses over [ZfaFuzzOutcome] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaFuzzOutcome.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaFuzzOutcomeLenses {
  const ZfaFuzzOutcomeLenses();

  ZorphyLens<ZfaFuzzOutcome, ZfaFuzzCase> get probe =>
      const ZorphyLens<ZfaFuzzOutcome, ZfaFuzzCase>(
        path: ZfaFuzzOutcome.probePointer,
        get: _getProbe,
        set: _setProbe,
      );

  static ZfaFuzzCase _getProbe(ZfaFuzzOutcome root) => root.probe;

  static ZfaFuzzOutcome _setProbe(ZfaFuzzOutcome root, ZfaFuzzCase value) =>
      root.copyWith(probe: value);

  ZorphyLens<ZfaFuzzOutcome, bool> get refused =>
      const ZorphyLens<ZfaFuzzOutcome, bool>(
        path: ZfaFuzzOutcome.refusedPointer,
        get: _getRefused,
        set: _setRefused,
      );

  static bool _getRefused(ZfaFuzzOutcome root) => root.refused;

  static ZfaFuzzOutcome _setRefused(ZfaFuzzOutcome root, bool value) =>
      root.copyWith(refused: value);
}

/// Typed lenses over [ZfaFuzzRejection] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaFuzzRejection.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaFuzzRejectionLenses {
  const ZfaFuzzRejectionLenses();

  ZorphyLens<ZfaFuzzRejection, int> get index =>
      const ZorphyLens<ZfaFuzzRejection, int>(
        path: ZfaFuzzRejection.indexPointer,
        get: _getIndex,
        set: _setIndex,
      );

  static int _getIndex(ZfaFuzzRejection root) => root.index;

  static ZfaFuzzRejection _setIndex(ZfaFuzzRejection root, int value) =>
      root.copyWith(index: value);

  ZorphyLens<ZfaFuzzRejection, String> get reason =>
      const ZorphyLens<ZfaFuzzRejection, String>(
        path: ZfaFuzzRejection.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static String _getReason(ZfaFuzzRejection root) => root.reason;

  static ZfaFuzzRejection _setReason(ZfaFuzzRejection root, String value) =>
      root.copyWith(reason: value);
}

/// Typed lenses over [ZfaFuzzReport] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaFuzzReport.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaFuzzReportLenses {
  const ZfaFuzzReportLenses();

  ZorphyLens<ZfaFuzzReport, List<ZfaFuzzOutcome>> get rows =>
      const ZorphyLens<ZfaFuzzReport, List<ZfaFuzzOutcome>>(
        path: ZfaFuzzReport.rowsPointer,
        get: _getRows,
        set: _setRows,
      );

  static List<ZfaFuzzOutcome> _getRows(ZfaFuzzReport root) => root.rows;

  static ZfaFuzzReport _setRows(
    ZfaFuzzReport root,
    List<ZfaFuzzOutcome> value,
  ) => root.copyWith(rows: value);

  ZorphyLens<ZfaFuzzReport, List<ZfaFuzzRejection>> get rejected =>
      const ZorphyLens<ZfaFuzzReport, List<ZfaFuzzRejection>>(
        path: ZfaFuzzReport.rejectedPointer,
        get: _getRejected,
        set: _setRejected,
      );

  static List<ZfaFuzzRejection> _getRejected(ZfaFuzzReport root) =>
      root.rejected;

  static ZfaFuzzReport _setRejected(
    ZfaFuzzReport root,
    List<ZfaFuzzRejection> value,
  ) => root.copyWith(rejected: value);

  ZorphyLens<ZfaFuzzReport, int> get corpusSize =>
      const ZorphyLens<ZfaFuzzReport, int>(
        path: ZfaFuzzReport.corpusSizePointer,
        get: _getCorpusSize,
        set: _setCorpusSize,
      );

  static int _getCorpusSize(ZfaFuzzReport root) => root.corpusSize;

  static ZfaFuzzReport _setCorpusSize(ZfaFuzzReport root, int value) =>
      root.copyWith(corpusSize: value);
}

/// Typed field descriptors over [ZfaFuzzCase] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaFuzzCaseFields.all`.
abstract final class ZfaFuzzCaseFields {
  static const ZorphyField<ZfaFuzzCase, String> id =
      ZorphyField<ZfaFuzzCase, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: ZfaFuzzCase.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<ZfaFuzzCase, String> pointer =
      ZorphyField<ZfaFuzzCase, String>(
        name: 'pointer',
        jsonKey: 'pointer',
        pointer: ZfaFuzzCase.pointerPointer,
        get: _getPointer,
        set: _setPointer,
      );

  static const ZorphyField<ZfaFuzzCase, String> category =
      ZorphyField<ZfaFuzzCase, String>(
        name: 'category',
        jsonKey: 'category',
        pointer: ZfaFuzzCase.categoryPointer,
        get: _getCategory,
        set: _setCategory,
      );

  static const ZorphyField<ZfaFuzzCase, Map<String, Object?>> wire =
      ZorphyField<ZfaFuzzCase, Map<String, Object?>>(
        name: 'wire',
        jsonKey: 'wire',
        pointer: ZfaFuzzCase.wirePointer,
        get: _getWire,
        set: _setWire,
      );

  static const ZorphyField<ZfaFuzzCase, int> corpusIndex =
      ZorphyField<ZfaFuzzCase, int>(
        name: 'corpusIndex',
        jsonKey: 'corpusIndex',
        pointer: ZfaFuzzCase.corpusIndexPointer,
        get: _getCorpusIndex,
        set: _setCorpusIndex,
      );

  static final List<ZorphyField<ZfaFuzzCase, Object?>> all = List.unmodifiable([
    id.asObject,
    pointer.asObject,
    category.asObject,
    wire.asObject,
    corpusIndex.asObject,
  ]);

  static String _getId(ZfaFuzzCase root) => root.id;

  static ZfaFuzzCase _setId(ZfaFuzzCase root, String value) =>
      root.copyWith(id: value);

  static String _getPointer(ZfaFuzzCase root) => root.pointer;

  static ZfaFuzzCase _setPointer(ZfaFuzzCase root, String value) =>
      root.copyWith(pointer: value);

  static String _getCategory(ZfaFuzzCase root) => root.category;

  static ZfaFuzzCase _setCategory(ZfaFuzzCase root, String value) =>
      root.copyWith(category: value);

  static Map<String, Object?> _getWire(ZfaFuzzCase root) => root.wire;

  static ZfaFuzzCase _setWire(ZfaFuzzCase root, Map<String, Object?> value) =>
      root.copyWith(wire: value);

  static int _getCorpusIndex(ZfaFuzzCase root) => root.corpusIndex;

  static ZfaFuzzCase _setCorpusIndex(ZfaFuzzCase root, int value) =>
      root.copyWith(corpusIndex: value);
}

/// Typed field descriptors over [ZfaFuzzOutcome] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaFuzzOutcomeFields.all`.
abstract final class ZfaFuzzOutcomeFields {
  static const ZorphyField<ZfaFuzzOutcome, ZfaFuzzCase> probe =
      ZorphyField<ZfaFuzzOutcome, ZfaFuzzCase>(
        name: 'probe',
        jsonKey: 'probe',
        pointer: ZfaFuzzOutcome.probePointer,
        get: _getProbe,
        set: _setProbe,
      );

  static const ZorphyField<ZfaFuzzOutcome, bool> refused =
      ZorphyField<ZfaFuzzOutcome, bool>(
        name: 'refused',
        jsonKey: 'refused',
        pointer: ZfaFuzzOutcome.refusedPointer,
        get: _getRefused,
        set: _setRefused,
      );

  static final List<ZorphyField<ZfaFuzzOutcome, Object?>> all =
      List.unmodifiable([probe.asObject, refused.asObject]);

  static ZfaFuzzCase _getProbe(ZfaFuzzOutcome root) => root.probe;

  static ZfaFuzzOutcome _setProbe(ZfaFuzzOutcome root, ZfaFuzzCase value) =>
      root.copyWith(probe: value);

  static bool _getRefused(ZfaFuzzOutcome root) => root.refused;

  static ZfaFuzzOutcome _setRefused(ZfaFuzzOutcome root, bool value) =>
      root.copyWith(refused: value);
}

/// Typed field descriptors over [ZfaFuzzRejection] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaFuzzRejectionFields.all`.
abstract final class ZfaFuzzRejectionFields {
  static const ZorphyField<ZfaFuzzRejection, int> index =
      ZorphyField<ZfaFuzzRejection, int>(
        name: 'index',
        jsonKey: 'index',
        pointer: ZfaFuzzRejection.indexPointer,
        get: _getIndex,
        set: _setIndex,
      );

  static const ZorphyField<ZfaFuzzRejection, String> reason =
      ZorphyField<ZfaFuzzRejection, String>(
        name: 'reason',
        jsonKey: 'reason',
        pointer: ZfaFuzzRejection.reasonPointer,
        get: _getReason,
        set: _setReason,
      );

  static final List<ZorphyField<ZfaFuzzRejection, Object?>> all =
      List.unmodifiable([index.asObject, reason.asObject]);

  static int _getIndex(ZfaFuzzRejection root) => root.index;

  static ZfaFuzzRejection _setIndex(ZfaFuzzRejection root, int value) =>
      root.copyWith(index: value);

  static String _getReason(ZfaFuzzRejection root) => root.reason;

  static ZfaFuzzRejection _setReason(ZfaFuzzRejection root, String value) =>
      root.copyWith(reason: value);
}

/// Typed field descriptors over [ZfaFuzzReport] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaFuzzReportFields.all`.
abstract final class ZfaFuzzReportFields {
  static const ZorphyField<ZfaFuzzReport, List<ZfaFuzzOutcome>> rows =
      ZorphyField<ZfaFuzzReport, List<ZfaFuzzOutcome>>(
        name: 'rows',
        jsonKey: 'rows',
        pointer: ZfaFuzzReport.rowsPointer,
        get: _getRows,
        set: _setRows,
      );

  static const ZorphyField<ZfaFuzzReport, List<ZfaFuzzRejection>> rejected =
      ZorphyField<ZfaFuzzReport, List<ZfaFuzzRejection>>(
        name: 'rejected',
        jsonKey: 'rejected',
        pointer: ZfaFuzzReport.rejectedPointer,
        get: _getRejected,
        set: _setRejected,
      );

  static const ZorphyField<ZfaFuzzReport, int> corpusSize =
      ZorphyField<ZfaFuzzReport, int>(
        name: 'corpusSize',
        jsonKey: 'corpusSize',
        pointer: ZfaFuzzReport.corpusSizePointer,
        get: _getCorpusSize,
        set: _setCorpusSize,
      );

  static final List<ZorphyField<ZfaFuzzReport, Object?>> all =
      List.unmodifiable([
        rows.asObject,
        rejected.asObject,
        corpusSize.asObject,
      ]);

  static List<ZfaFuzzOutcome> _getRows(ZfaFuzzReport root) => root.rows;

  static ZfaFuzzReport _setRows(
    ZfaFuzzReport root,
    List<ZfaFuzzOutcome> value,
  ) => root.copyWith(rows: value);

  static List<ZfaFuzzRejection> _getRejected(ZfaFuzzReport root) =>
      root.rejected;

  static ZfaFuzzReport _setRejected(
    ZfaFuzzReport root,
    List<ZfaFuzzRejection> value,
  ) => root.copyWith(rejected: value);

  static int _getCorpusSize(ZfaFuzzReport root) => root.corpusSize;

  static ZfaFuzzReport _setCorpusSize(ZfaFuzzReport root, int value) =>
      root.copyWith(corpusSize: value);
}

/// The reflection-free value descriptor for [ZfaFuzzCase] (arrrrny/zorphy#1167).
final class _ZfaFuzzCaseDescriptor
    implements ZorphyValueDescriptor<ZfaFuzzCase> {
  const _ZfaFuzzCaseDescriptor._();

  static final List<ZorphyDescriptorField<ZfaFuzzCase, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaFuzzCase, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<ZfaFuzzCase, Object?>(
      'pointer',
      (entity) => entity.pointer,
      (entity, value) => entity.copyWith(pointer: value as String),
    )),
    (ZorphyDescriptorField<ZfaFuzzCase, Object?>(
      'category',
      (entity) => entity.category,
      (entity, value) => entity.copyWith(category: value as String),
    )),
    (ZorphyDescriptorField<ZfaFuzzCase, Object?>(
      'wire',
      (entity) => entity.wire,
      (entity, value) => entity.copyWith(wire: value as Map<String, Object?>),
    )),
    (ZorphyDescriptorField<ZfaFuzzCase, Object?>(
      'corpusIndex',
      (entity) => entity.corpusIndex,
      (entity, value) => entity.copyWith(corpusIndex: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaFuzzCase.idPointer,
    ZfaFuzzCase.pointerPointer,
    ZfaFuzzCase.categoryPointer,
    ZfaFuzzCase.wirePointer,
    ZfaFuzzCase.corpusIndexPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaFuzzCase.idPointer,
    ZfaFuzzCase.pointerPointer,
    ZfaFuzzCase.categoryPointer,
    ZfaFuzzCase.wirePointer,
    ZfaFuzzCase.corpusIndexPointer,
  ];

  String get typeName {
    return 'ZfaFuzzCase';
  }

  List<ZorphyDescriptorField<ZfaFuzzCase, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaFuzzCase, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<ZfaFuzzCase, Object?>(
        'pointer',
        (entity) => entity.pointer,
        (entity, value) => entity.copyWith(pointer: value as String),
      ),
      ZorphyDescriptorField<ZfaFuzzCase, Object?>(
        'category',
        (entity) => entity.category,
        (entity, value) => entity.copyWith(category: value as String),
      ),
      ZorphyDescriptorField<ZfaFuzzCase, Object?>(
        'wire',
        (entity) => entity.wire,
        (entity, value) => entity.copyWith(wire: value as Map<String, Object?>),
      ),
      ZorphyDescriptorField<ZfaFuzzCase, Object?>(
        'corpusIndex',
        (entity) => entity.corpusIndex,
        (entity, value) => entity.copyWith(corpusIndex: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaFuzzCase entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaFuzzCase> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaFuzzCase.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaFuzzCase, Object?>? fieldByPath(String jsonPointer) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaFuzzCase, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [ZfaFuzzOutcome] (arrrrny/zorphy#1167).
final class _ZfaFuzzOutcomeDescriptor
    implements ZorphyValueDescriptor<ZfaFuzzOutcome> {
  const _ZfaFuzzOutcomeDescriptor._();

  static final List<ZorphyDescriptorField<ZfaFuzzOutcome, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaFuzzOutcome, Object?>(
      'probe',
      (entity) => entity.probe,
      (entity, value) => entity.copyWith(probe: value as ZfaFuzzCase),
    )),
    (ZorphyDescriptorField<ZfaFuzzOutcome, Object?>(
      'refused',
      (entity) => entity.refused,
      (entity, value) => entity.copyWith(refused: value as bool),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaFuzzOutcome.probePointer,
    ZfaFuzzOutcome.refusedPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaFuzzOutcome.probePointer,
    ZfaFuzzOutcome.refusedPointer,
  ];

  String get typeName {
    return 'ZfaFuzzOutcome';
  }

  List<ZorphyDescriptorField<ZfaFuzzOutcome, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaFuzzOutcome, Object?>(
        'probe',
        (entity) => entity.probe,
        (entity, value) => entity.copyWith(probe: value as ZfaFuzzCase),
      ),
      ZorphyDescriptorField<ZfaFuzzOutcome, Object?>(
        'refused',
        (entity) => entity.refused,
        (entity, value) => entity.copyWith(refused: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaFuzzOutcome entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaFuzzOutcome> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaFuzzOutcome.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaFuzzOutcome, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaFuzzOutcome, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [ZfaFuzzRejection] (arrrrny/zorphy#1167).
final class _ZfaFuzzRejectionDescriptor
    implements ZorphyValueDescriptor<ZfaFuzzRejection> {
  const _ZfaFuzzRejectionDescriptor._();

  static final List<ZorphyDescriptorField<ZfaFuzzRejection, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaFuzzRejection, Object?>(
      'index',
      (entity) => entity.index,
      (entity, value) => entity.copyWith(index: value as int),
    )),
    (ZorphyDescriptorField<ZfaFuzzRejection, Object?>(
      'reason',
      (entity) => entity.reason,
      (entity, value) => entity.copyWith(reason: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaFuzzRejection.indexPointer,
    ZfaFuzzRejection.reasonPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaFuzzRejection.indexPointer,
    ZfaFuzzRejection.reasonPointer,
  ];

  String get typeName {
    return 'ZfaFuzzRejection';
  }

  List<ZorphyDescriptorField<ZfaFuzzRejection, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaFuzzRejection, Object?>(
        'index',
        (entity) => entity.index,
        (entity, value) => entity.copyWith(index: value as int),
      ),
      ZorphyDescriptorField<ZfaFuzzRejection, Object?>(
        'reason',
        (entity) => entity.reason,
        (entity, value) => entity.copyWith(reason: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaFuzzRejection entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaFuzzRejection> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaFuzzRejection.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaFuzzRejection, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaFuzzRejection, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [ZfaFuzzReport] (arrrrny/zorphy#1167).
final class _ZfaFuzzReportDescriptor
    implements ZorphyValueDescriptor<ZfaFuzzReport> {
  const _ZfaFuzzReportDescriptor._();

  static final List<ZorphyDescriptorField<ZfaFuzzReport, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaFuzzReport, Object?>(
      'rows',
      (entity) => entity.rows,
      (entity, value) => entity.copyWith(rows: value as List<ZfaFuzzOutcome>),
    )),
    (ZorphyDescriptorField<ZfaFuzzReport, Object?>(
      'rejected',
      (entity) => entity.rejected,
      (entity, value) =>
          entity.copyWith(rejected: value as List<ZfaFuzzRejection>),
    )),
    (ZorphyDescriptorField<ZfaFuzzReport, Object?>(
      'corpusSize',
      (entity) => entity.corpusSize,
      (entity, value) => entity.copyWith(corpusSize: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaFuzzReport.rowsPointer,
    ZfaFuzzReport.rejectedPointer,
    ZfaFuzzReport.corpusSizePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaFuzzReport.rowsPointer,
    ZfaFuzzReport.rejectedPointer,
    ZfaFuzzReport.corpusSizePointer,
  ];

  String get typeName {
    return 'ZfaFuzzReport';
  }

  List<ZorphyDescriptorField<ZfaFuzzReport, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaFuzzReport, Object?>(
        'rows',
        (entity) => entity.rows,
        (entity, value) => entity.copyWith(rows: value as List<ZfaFuzzOutcome>),
      ),
      ZorphyDescriptorField<ZfaFuzzReport, Object?>(
        'rejected',
        (entity) => entity.rejected,
        (entity, value) =>
            entity.copyWith(rejected: value as List<ZfaFuzzRejection>),
      ),
      ZorphyDescriptorField<ZfaFuzzReport, Object?>(
        'corpusSize',
        (entity) => entity.corpusSize,
        (entity, value) => entity.copyWith(corpusSize: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaFuzzReport entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaFuzzReport> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaFuzzReport.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaFuzzReport, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaFuzzReport, Object?>? _descriptorByPointer(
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
