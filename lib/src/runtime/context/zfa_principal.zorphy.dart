// dart format width=80
part of 'zfa_principal.dart';

// ignore_for_file: type=lint
final class ZfaPrincipal
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaPrincipal({
    this.id = '',
    this.kind = ZfaPrincipalKind.anonymous,
    this.scopes = const <String>[],
  });

  ZfaPrincipal.fromTrusted({
    this.id = '',
    this.kind = ZfaPrincipalKind.anonymous,
    List<String> scopes = const <String>[],
  }) : scopes = List<String>.unmodifiable(scopes);

  final String id;

  final ZfaPrincipalKind kind;

  final List<String> scopes;

  static const ZfaPrincipalLenses lenses = ZfaPrincipalLenses();

  static const ZorphyValueDescriptor<ZfaPrincipal> descriptor =
      _ZfaPrincipalDescriptor._();

  static const String idPointer = '/id';

  static const String kindPointer = '/kind';

  static const String scopesPointer = '/scopes';

  ZfaPrincipalCopyWith get copyWith => _ZfaPrincipalCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaPrincipal &&
        this.id == other.id &&
        this.kind == other.kind &&
        ZorphyCollections.equals(this.scopes, other.scopes);
  }

  @override
  int get hashCode =>
      Object.hashAll([id, kind, ZorphyCollections.hash(scopes)]);

  @override
  String toString() =>
      'ZfaPrincipal(id: ${id}, kind: ${kind}, scopes: ${scopes})';

  static ZorphyBoundaryResult<ZfaPrincipal> fromWire(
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
      return BoundaryErr<ZfaPrincipal>(
        targetType: 'ZfaPrincipal',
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
        if (!<String>{'id', 'kind', 'scopes'}.contains(key)) {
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
    String? _id;
    if (rawMap.containsKey('id')) {
      _id = _boundaryAs<String>(raw_id, idPointer, violations);
    }
    final Object? raw_kind = rawMap['kind'];
    ZfaPrincipalKind? _kind;
    if (rawMap.containsKey('kind')) {
      _kind = ZorphyPatchWire.enumByName<ZfaPrincipalKind>(
        ZfaPrincipalKind.values,
        raw_kind,
        kindPointer,
        violations,
      );
    }
    final Object? raw_scopes = rawMap['scopes'];
    List<String>? _scopes;
    if (rawMap.containsKey('scopes')) {
      final list_scopes = _boundaryList(raw_scopes, scopesPointer, violations);
      if (list_scopes != null) {
        final decoded_scopes = <String>[];
        for (var i = 0; i < list_scopes.length; i++) {
          final path_scopes = scopesPointer + '[$i]';
          final element_scopes = _boundaryAs<String>(
            list_scopes[i],
            path_scopes,
            violations,
          );
          if (element_scopes != null) {
            decoded_scopes.add(element_scopes);
          }
        }
        _scopes = decoded_scopes;
      }
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaPrincipal>(
        targetType: 'ZfaPrincipal',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaPrincipal>(
      ZfaPrincipal.fromTrusted(
        id: rawMap.containsKey('id') ? _id! : _zorphyDefault_id(),
        kind: rawMap.containsKey('kind') ? _kind! : _zorphyDefault_kind(),
        scopes: rawMap.containsKey('scopes')
            ? _scopes!
            : _zorphyDefault_scopes(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaPrincipal',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['kind'] = EnumName(this.kind).name;
    map['scopes'] = this.scopes;
    return map;
  }

  static String _zorphyDefault_id() {
    return '';
  }

  static ZfaPrincipalKind _zorphyDefault_kind() {
    return ZfaPrincipalKind.anonymous;
  }

  static List<String> _zorphyDefault_scopes() {
    return const <String>[];
  }

  static ZorphyBoundaryResult<ZfaPrincipal> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaPrincipal.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaPrincipal].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaPrincipal, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<ZfaPrincipal, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      kindPointer => ZorphyLens<ZfaPrincipal, Object?>(
        path: kindPointer,
        get: (root) => root.kind,
        set: (root, value) => root.copyWith(kind: value as ZfaPrincipalKind),
      ),
      scopesPointer => ZorphyLens<ZfaPrincipal, Object?>(
        path: scopesPointer,
        get: (root) => root.scopes,
        set: (root, value) => root.copyWith(scopes: value as List<String>),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaPrincipalCopyWith {
  ZfaPrincipal call({String? id, ZfaPrincipalKind? kind, List<String>? scopes});
}

final class _ZfaPrincipalCopyWith implements ZfaPrincipalCopyWith {
  const _ZfaPrincipalCopyWith(this._value);

  final ZfaPrincipal _value;

  @override
  ZfaPrincipal call({Object? id, Object? kind, Object? scopes}) {
    _value;
    return ZfaPrincipal.fromTrusted(
      id: id == null ? _value.id : id as String,
      kind: kind == null ? _value.kind : kind as ZfaPrincipalKind,
      scopes: scopes == null ? _value.scopes : scopes as List<String>,
    );
  }
}

class ZfaPrincipalMockData {
  ZfaPrincipalMockData._();

  static ZfaPrincipal single({int seed = 0, int depth = 0}) {
    return ZfaPrincipal.fromTrusted(
      id: 'id-${seed}',
      kind: ZfaPrincipalKind.values[seed % ZfaPrincipalKind.values.length],
      scopes: ['scopes-${seed}'],
    );
  }

  static ZfaPrincipal? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaPrincipal> list({int count = 10}) {
    return List<ZfaPrincipal>.generate(count, (index) => single(seed: index));
  }
}

class ZfaPrincipalWireFixtures {
  ZfaPrincipalWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaPrincipalMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['scopes'] = 'not-a-list');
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

/// Typed lenses over [ZfaPrincipal] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaPrincipal.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaPrincipalLenses {
  const ZfaPrincipalLenses();

  ZorphyLens<ZfaPrincipal, String> get id =>
      const ZorphyLens<ZfaPrincipal, String>(
        path: ZfaPrincipal.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(ZfaPrincipal root) => root.id;

  static ZfaPrincipal _setId(ZfaPrincipal root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<ZfaPrincipal, ZfaPrincipalKind> get kind =>
      const ZorphyLens<ZfaPrincipal, ZfaPrincipalKind>(
        path: ZfaPrincipal.kindPointer,
        get: _getKind,
        set: _setKind,
      );

  static ZfaPrincipalKind _getKind(ZfaPrincipal root) => root.kind;

  static ZfaPrincipal _setKind(ZfaPrincipal root, ZfaPrincipalKind value) =>
      root.copyWith(kind: value);

  ZorphyLens<ZfaPrincipal, List<String>> get scopes =>
      const ZorphyLens<ZfaPrincipal, List<String>>(
        path: ZfaPrincipal.scopesPointer,
        get: _getScopes,
        set: _setScopes,
      );

  static List<String> _getScopes(ZfaPrincipal root) => root.scopes;

  static ZfaPrincipal _setScopes(ZfaPrincipal root, List<String> value) =>
      root.copyWith(scopes: value);
}

/// Typed field descriptors over [ZfaPrincipal] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaPrincipalFields.all`.
abstract final class ZfaPrincipalFields {
  static const ZorphyField<ZfaPrincipal, String> id =
      ZorphyField<ZfaPrincipal, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: ZfaPrincipal.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<ZfaPrincipal, ZfaPrincipalKind> kind =
      ZorphyField<ZfaPrincipal, ZfaPrincipalKind>(
        name: 'kind',
        jsonKey: 'kind',
        pointer: ZfaPrincipal.kindPointer,
        get: _getKind,
        set: _setKind,
      );

  static const ZorphyField<ZfaPrincipal, List<String>> scopes =
      ZorphyField<ZfaPrincipal, List<String>>(
        name: 'scopes',
        jsonKey: 'scopes',
        pointer: ZfaPrincipal.scopesPointer,
        get: _getScopes,
        set: _setScopes,
      );

  static final List<ZorphyField<ZfaPrincipal, Object?>> all = List.unmodifiable(
    [id.asObject, kind.asObject, scopes.asObject],
  );

  static String _getId(ZfaPrincipal root) => root.id;

  static ZfaPrincipal _setId(ZfaPrincipal root, String value) =>
      root.copyWith(id: value);

  static ZfaPrincipalKind _getKind(ZfaPrincipal root) => root.kind;

  static ZfaPrincipal _setKind(ZfaPrincipal root, ZfaPrincipalKind value) =>
      root.copyWith(kind: value);

  static List<String> _getScopes(ZfaPrincipal root) => root.scopes;

  static ZfaPrincipal _setScopes(ZfaPrincipal root, List<String> value) =>
      root.copyWith(scopes: value);
}

/// The reflection-free value descriptor for [ZfaPrincipal] (arrrrny/zorphy#1167).
final class _ZfaPrincipalDescriptor
    implements ZorphyValueDescriptor<ZfaPrincipal> {
  const _ZfaPrincipalDescriptor._();

  static final List<ZorphyDescriptorField<ZfaPrincipal, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaPrincipal, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<ZfaPrincipal, Object?>(
      'kind',
      (entity) => entity.kind,
      (entity, value) => entity.copyWith(kind: value as ZfaPrincipalKind),
    )),
    (ZorphyDescriptorField<ZfaPrincipal, Object?>(
      'scopes',
      (entity) => entity.scopes,
      (entity, value) => entity.copyWith(scopes: value as List<String>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaPrincipal.idPointer,
    ZfaPrincipal.kindPointer,
    ZfaPrincipal.scopesPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaPrincipal.idPointer,
    ZfaPrincipal.kindPointer,
    ZfaPrincipal.scopesPointer,
  ];

  String get typeName {
    return 'ZfaPrincipal';
  }

  List<ZorphyDescriptorField<ZfaPrincipal, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaPrincipal, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<ZfaPrincipal, Object?>(
        'kind',
        (entity) => entity.kind,
        (entity, value) => entity.copyWith(kind: value as ZfaPrincipalKind),
      ),
      ZorphyDescriptorField<ZfaPrincipal, Object?>(
        'scopes',
        (entity) => entity.scopes,
        (entity, value) => entity.copyWith(scopes: value as List<String>),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaPrincipal entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaPrincipal> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaPrincipal.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaPrincipal, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaPrincipal, Object?>? _descriptorByPointer(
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
