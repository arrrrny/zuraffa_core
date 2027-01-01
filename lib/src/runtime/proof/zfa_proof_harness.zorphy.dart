// dart format width=80
part of 'zfa_proof_harness.dart';

// ignore_for_file: type=lint
final class ZfaMutantRow
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaMutantRow({
    required this.id,
    required this.description,
    required this.killed,
  });

  const ZfaMutantRow.fromTrusted({
    required this.id,
    required this.description,
    required this.killed,
  });

  final String id;

  final String description;

  final bool killed;

  static const ZfaMutantRowLenses lenses = ZfaMutantRowLenses();

  static const ZorphyValueDescriptor<ZfaMutantRow> descriptor =
      _ZfaMutantRowDescriptor._();

  static const String idPointer = '/id';

  static const String descriptionPointer = '/description';

  static const String killedPointer = '/killed';

  ZfaMutantRowCopyWith get copyWith => _ZfaMutantRowCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaMutantRow &&
        this.id == other.id &&
        this.description == other.description &&
        this.killed == other.killed;
  }

  @override
  int get hashCode => Object.hashAll([id, description, killed]);

  @override
  String toString() =>
      'ZfaMutantRow(id: ${id}, description: ${description}, killed: ${killed})';

  static ZorphyBoundaryResult<ZfaMutantRow> fromWire(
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
      return BoundaryErr<ZfaMutantRow>(
        targetType: 'ZfaMutantRow',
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
        if (!<String>{'id', 'description', 'killed'}.contains(key)) {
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
    final Object? raw_description = rawMap['description'];
    final String? _description = _boundaryAs<String>(
      raw_description,
      descriptionPointer,
      violations,
    );
    final Object? raw_killed = rawMap['killed'];
    final bool? _killed = _boundaryAs<bool>(
      raw_killed,
      killedPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaMutantRow>(
        targetType: 'ZfaMutantRow',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaMutantRow>(
      ZfaMutantRow.fromTrusted(
        id: _id!,
        description: _description!,
        killed: _killed!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaMutantRow',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['description'] = this.description;
    map['killed'] = this.killed;
    return map;
  }

  static ZorphyBoundaryResult<ZfaMutantRow> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaMutantRow.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaMutantRow].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaMutantRow, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<ZfaMutantRow, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      descriptionPointer => ZorphyLens<ZfaMutantRow, Object?>(
        path: descriptionPointer,
        get: (root) => root.description,
        set: (root, value) => root.copyWith(description: value as String),
      ),
      killedPointer => ZorphyLens<ZfaMutantRow, Object?>(
        path: killedPointer,
        get: (root) => root.killed,
        set: (root, value) => root.copyWith(killed: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaMutantRowCopyWith {
  ZfaMutantRow call({String? id, String? description, bool? killed});
}

final class _ZfaMutantRowCopyWith implements ZfaMutantRowCopyWith {
  const _ZfaMutantRowCopyWith(this._value);

  final ZfaMutantRow _value;

  @override
  ZfaMutantRow call({Object? id, Object? description, Object? killed}) {
    _value;
    return ZfaMutantRow.fromTrusted(
      id: id == null ? _value.id : id as String,
      description: description == null
          ? _value.description
          : description as String,
      killed: killed == null ? _value.killed : killed as bool,
    );
  }
}

class ZfaMutantRowMockData {
  ZfaMutantRowMockData._();

  static ZfaMutantRow single({int seed = 0, int depth = 0}) {
    return ZfaMutantRow.fromTrusted(
      id: 'id-${seed}',
      description: 'description-${seed}',
      killed: (seed + 309) % 2 == 0,
    );
  }

  static ZfaMutantRow? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaMutantRow> list({int count = 10}) {
    return List<ZfaMutantRow>.generate(count, (index) => single(seed: index));
  }
}

class ZfaMutantRowWireFixtures {
  ZfaMutantRowWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaMutantRowMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('description'));
    maps.add(Map<String, Object?>.of(base)..['description'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('killed'));
    maps.add(Map<String, Object?>.of(base)..['killed'] = 'not-a-bool');
    return maps;
  }
}

final class ZfaProofReport
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaProofReport({required this.mutants});

  ZfaProofReport.fromTrusted({required List<ZfaMutantRow> mutants})
    : mutants = List<ZfaMutantRow>.unmodifiable(mutants);

  final List<ZfaMutantRow> mutants;

  static const ZfaProofReportLenses lenses = ZfaProofReportLenses();

  static const ZorphyValueDescriptor<ZfaProofReport> descriptor =
      _ZfaProofReportDescriptor._();

  static const String mutantsPointer = '/mutants';

  ZfaProofReportCopyWith get copyWith => _ZfaProofReportCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaProofReport &&
        ZorphyCollections.equals(this.mutants, other.mutants);
  }

  @override
  int get hashCode => Object.hashAll([ZorphyCollections.hash(mutants)]);

  @override
  String toString() => 'ZfaProofReport(mutants: ${mutants})';

  static ZorphyBoundaryResult<ZfaProofReport> fromWire(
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
      return BoundaryErr<ZfaProofReport>(
        targetType: 'ZfaProofReport',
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
        if (!<String>{'mutants'}.contains(key)) {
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
    final Object? raw_mutants = rawMap['mutants'];
    List<ZfaMutantRow>? _mutants;
    final list_mutants = _boundaryList(raw_mutants, mutantsPointer, violations);
    if (list_mutants != null) {
      final decoded_mutants = <ZfaMutantRow>[];
      for (var i = 0; i < list_mutants.length; i++) {
        final path_mutants = mutantsPointer + '[$i]';
        final element_mutants = _boundaryObject(
          list_mutants[i],
          path_mutants,
          violations,
        );
        if (element_mutants != null) {
          ZfaMutantRow.fromWire(
            element_mutants,
            mode: mode,
            depth: depth + 1,
            maxDepth: maxDepth,
          ).fold(
            (value) => decoded_mutants.add(value),
            (error) => violations.addAll(
              _boundaryPrefix(error.violations, path_mutants),
            ),
          );
        }
      }
      _mutants = decoded_mutants;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaProofReport>(
        targetType: 'ZfaProofReport',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaProofReport>(
      ZfaProofReport.fromTrusted(mutants: _mutants!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaProofReport',
      );
    }
    final map = <String, Object?>{};
    map['mutants'] = this.mutants
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    return map;
  }

  static ZorphyBoundaryResult<ZfaProofReport> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaProofReport.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaProofReport].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaProofReport, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      mutantsPointer => ZorphyLens<ZfaProofReport, Object?>(
        path: mutantsPointer,
        get: (root) => root.mutants,
        set: (root, value) =>
            root.copyWith(mutants: value as List<ZfaMutantRow>),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaProofReportCopyWith {
  ZfaProofReport call({List<ZfaMutantRow>? mutants});
}

final class _ZfaProofReportCopyWith implements ZfaProofReportCopyWith {
  const _ZfaProofReportCopyWith(this._value);

  final ZfaProofReport _value;

  @override
  ZfaProofReport call({Object? mutants}) {
    _value;
    return ZfaProofReport.fromTrusted(
      mutants: mutants == null ? _value.mutants : mutants as List<ZfaMutantRow>,
    );
  }
}

class ZfaProofReportMockData {
  ZfaProofReportMockData._();

  static ZfaProofReport single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'ZfaProofReportMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return ZfaProofReport.fromTrusted(
      mutants: [
        ?ZfaMutantRowMockData.maybeSingle(seed: seed, depth: depth + 1),
      ],
    );
  }

  static ZfaProofReport? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaProofReport> list({int count = 10}) {
    return List<ZfaProofReport>.generate(count, (index) => single(seed: index));
  }
}

class ZfaProofReportWireFixtures {
  ZfaProofReportWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaProofReportMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('mutants'));
    maps.add(Map<String, Object?>.of(base)..['mutants'] = 'not-a-list');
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

/// Typed lenses over [ZfaMutantRow] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaMutantRow.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaMutantRowLenses {
  const ZfaMutantRowLenses();

  ZorphyLens<ZfaMutantRow, String> get id =>
      const ZorphyLens<ZfaMutantRow, String>(
        path: ZfaMutantRow.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(ZfaMutantRow root) => root.id;

  static ZfaMutantRow _setId(ZfaMutantRow root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<ZfaMutantRow, String> get description =>
      const ZorphyLens<ZfaMutantRow, String>(
        path: ZfaMutantRow.descriptionPointer,
        get: _getDescription,
        set: _setDescription,
      );

  static String _getDescription(ZfaMutantRow root) => root.description;

  static ZfaMutantRow _setDescription(ZfaMutantRow root, String value) =>
      root.copyWith(description: value);

  ZorphyLens<ZfaMutantRow, bool> get killed =>
      const ZorphyLens<ZfaMutantRow, bool>(
        path: ZfaMutantRow.killedPointer,
        get: _getKilled,
        set: _setKilled,
      );

  static bool _getKilled(ZfaMutantRow root) => root.killed;

  static ZfaMutantRow _setKilled(ZfaMutantRow root, bool value) =>
      root.copyWith(killed: value);
}

/// Typed lenses over [ZfaProofReport] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaProofReport.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaProofReportLenses {
  const ZfaProofReportLenses();

  ZorphyLens<ZfaProofReport, List<ZfaMutantRow>> get mutants =>
      const ZorphyLens<ZfaProofReport, List<ZfaMutantRow>>(
        path: ZfaProofReport.mutantsPointer,
        get: _getMutants,
        set: _setMutants,
      );

  static List<ZfaMutantRow> _getMutants(ZfaProofReport root) => root.mutants;

  static ZfaProofReport _setMutants(
    ZfaProofReport root,
    List<ZfaMutantRow> value,
  ) => root.copyWith(mutants: value);
}

/// Typed field descriptors over [ZfaMutantRow] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaMutantRowFields.all`.
abstract final class ZfaMutantRowFields {
  static const ZorphyField<ZfaMutantRow, String> id =
      ZorphyField<ZfaMutantRow, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: ZfaMutantRow.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<ZfaMutantRow, String> description =
      ZorphyField<ZfaMutantRow, String>(
        name: 'description',
        jsonKey: 'description',
        pointer: ZfaMutantRow.descriptionPointer,
        get: _getDescription,
        set: _setDescription,
      );

  static const ZorphyField<ZfaMutantRow, bool> killed =
      ZorphyField<ZfaMutantRow, bool>(
        name: 'killed',
        jsonKey: 'killed',
        pointer: ZfaMutantRow.killedPointer,
        get: _getKilled,
        set: _setKilled,
      );

  static final List<ZorphyField<ZfaMutantRow, Object?>> all = List.unmodifiable(
    [id.asObject, description.asObject, killed.asObject],
  );

  static String _getId(ZfaMutantRow root) => root.id;

  static ZfaMutantRow _setId(ZfaMutantRow root, String value) =>
      root.copyWith(id: value);

  static String _getDescription(ZfaMutantRow root) => root.description;

  static ZfaMutantRow _setDescription(ZfaMutantRow root, String value) =>
      root.copyWith(description: value);

  static bool _getKilled(ZfaMutantRow root) => root.killed;

  static ZfaMutantRow _setKilled(ZfaMutantRow root, bool value) =>
      root.copyWith(killed: value);
}

/// Typed field descriptors over [ZfaProofReport] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaProofReportFields.all`.
abstract final class ZfaProofReportFields {
  static const ZorphyField<ZfaProofReport, List<ZfaMutantRow>> mutants =
      ZorphyField<ZfaProofReport, List<ZfaMutantRow>>(
        name: 'mutants',
        jsonKey: 'mutants',
        pointer: ZfaProofReport.mutantsPointer,
        get: _getMutants,
        set: _setMutants,
      );

  static final List<ZorphyField<ZfaProofReport, Object?>> all =
      List.unmodifiable([mutants.asObject]);

  static List<ZfaMutantRow> _getMutants(ZfaProofReport root) => root.mutants;

  static ZfaProofReport _setMutants(
    ZfaProofReport root,
    List<ZfaMutantRow> value,
  ) => root.copyWith(mutants: value);
}

/// The reflection-free value descriptor for [ZfaMutantRow] (arrrrny/zorphy#1167).
final class _ZfaMutantRowDescriptor
    implements ZorphyValueDescriptor<ZfaMutantRow> {
  const _ZfaMutantRowDescriptor._();

  static final List<ZorphyDescriptorField<ZfaMutantRow, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaMutantRow, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<ZfaMutantRow, Object?>(
      'description',
      (entity) => entity.description,
      (entity, value) => entity.copyWith(description: value as String),
    )),
    (ZorphyDescriptorField<ZfaMutantRow, Object?>(
      'killed',
      (entity) => entity.killed,
      (entity, value) => entity.copyWith(killed: value as bool),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaMutantRow.idPointer,
    ZfaMutantRow.descriptionPointer,
    ZfaMutantRow.killedPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaMutantRow.idPointer,
    ZfaMutantRow.descriptionPointer,
    ZfaMutantRow.killedPointer,
  ];

  String get typeName {
    return 'ZfaMutantRow';
  }

  List<ZorphyDescriptorField<ZfaMutantRow, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaMutantRow, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<ZfaMutantRow, Object?>(
        'description',
        (entity) => entity.description,
        (entity, value) => entity.copyWith(description: value as String),
      ),
      ZorphyDescriptorField<ZfaMutantRow, Object?>(
        'killed',
        (entity) => entity.killed,
        (entity, value) => entity.copyWith(killed: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaMutantRow entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaMutantRow> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaMutantRow.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaMutantRow, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaMutantRow, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [ZfaProofReport] (arrrrny/zorphy#1167).
final class _ZfaProofReportDescriptor
    implements ZorphyValueDescriptor<ZfaProofReport> {
  const _ZfaProofReportDescriptor._();

  static final List<ZorphyDescriptorField<ZfaProofReport, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaProofReport, Object?>(
      'mutants',
      (entity) => entity.mutants,
      (entity, value) => entity.copyWith(mutants: value as List<ZfaMutantRow>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaProofReport.mutantsPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaProofReport.mutantsPointer,
  ];

  String get typeName {
    return 'ZfaProofReport';
  }

  List<ZorphyDescriptorField<ZfaProofReport, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaProofReport, Object?>(
        'mutants',
        (entity) => entity.mutants,
        (entity, value) =>
            entity.copyWith(mutants: value as List<ZfaMutantRow>),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaProofReport entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaProofReport> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaProofReport.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaProofReport, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaProofReport, Object?>? _descriptorByPointer(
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
