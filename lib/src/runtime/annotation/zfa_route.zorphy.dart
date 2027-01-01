// dart format width=80
part of 'zfa_route.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaRoute implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaRoute({
    required this.path,
    this.name,
    this.middleware = const <Type>[],
  });

  ZfaRoute.fromTrusted({
    required this.path,
    this.name,
    List<Type> middleware = const <Type>[],
  }) : middleware = List<Type>.unmodifiable(middleware);

  final String path;

  final String? name;

  final List<Type> middleware;

  static const ZfaRouteLenses lenses = ZfaRouteLenses();

  static const ZorphyValueDescriptor<ZfaRoute> descriptor =
      _ZfaRouteDescriptor._();

  static const String pathPointer = '/path';

  static const String namePointer = '/name';

  static const String middlewarePointer = '/middleware';

  ZfaRouteCopyWith get copyWith => _ZfaRouteCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaRoute &&
        this.path == other.path &&
        this.name == other.name &&
        ZorphyCollections.equals(this.middleware, other.middleware);
  }

  @override
  int get hashCode =>
      Object.hashAll([path, name, ZorphyCollections.hash(middleware)]);

  @override
  String toString() =>
      'ZfaRoute(path: ${path}, name: ${name}, middleware: ${middleware})';

  static ZorphyBoundaryResult<ZfaRoute> fromWire(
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
      return BoundaryErr<ZfaRoute>(
        targetType: 'ZfaRoute',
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
        if (!<String>{'path', 'name', 'middleware'}.contains(key)) {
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
    final Object? raw_path = rawMap['path'];
    final String? _path = _boundaryAs<String>(
      raw_path,
      pathPointer,
      violations,
    );
    final Object? raw_name = rawMap['name'];
    String? _name;
    if (raw_name != null) {
      _name = _boundaryAs<String>(raw_name, namePointer, violations);
    }
    final Object? raw_middleware = rawMap['middleware'];
    List<Type>? _middleware;
    if (rawMap.containsKey('middleware')) {
      final list_middleware = _boundaryList(
        raw_middleware,
        middlewarePointer,
        violations,
      );
      if (list_middleware != null) {
        final decoded_middleware = <Type>[];
        for (var i = 0; i < list_middleware.length; i++) {
          final path_middleware = middlewarePointer + '[$i]';
          final element_middleware = _boundaryAs<Type>(
            list_middleware[i],
            path_middleware,
            violations,
          );
          if (element_middleware != null) {
            decoded_middleware.add(element_middleware);
          }
        }
        _middleware = decoded_middleware;
      }
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaRoute>(
        targetType: 'ZfaRoute',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaRoute>(
      ZfaRoute.fromTrusted(
        path: _path!,
        name: _name,
        middleware: rawMap.containsKey('middleware')
            ? _middleware!
            : _zorphyDefault_middleware(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaRoute',
      );
    }
    final map = <String, Object?>{};
    map['path'] = this.path;
    final _name = this.name;
    if (_name != null) {
      map['name'] = _name;
    }
    map['middleware'] = this.middleware;
    return map;
  }

  static List<Type> _zorphyDefault_middleware() {
    return const <Type>[];
  }

  static ZorphyBoundaryResult<ZfaRoute> fromJson(Map<String, dynamic> json) {
    return ZfaRoute.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaRoute].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaRoute, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      pathPointer => ZorphyLens<ZfaRoute, Object?>(
        path: pathPointer,
        get: (root) => root.path,
        set: (root, value) => root.copyWith(path: value as String),
      ),
      namePointer => ZorphyLens<ZfaRoute, Object?>(
        path: namePointer,
        get: (root) => root.name,
        set: (root, value) => root.copyWith(name: value as String?),
      ),
      middlewarePointer => ZorphyLens<ZfaRoute, Object?>(
        path: middlewarePointer,
        get: (root) => root.middleware,
        set: (root, value) => root.copyWith(middleware: value as List<Type>),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaRouteCopyWith {
  ZfaRoute call({
    String? path,
    Object? name = _sentinel,
    List<Type>? middleware,
  });
}

final class _ZfaRouteCopyWith implements ZfaRouteCopyWith {
  const _ZfaRouteCopyWith(this._value);

  final ZfaRoute _value;

  @override
  ZfaRoute call({Object? path, Object? name = _sentinel, Object? middleware}) {
    _value;
    return ZfaRoute.fromTrusted(
      path: path == null ? _value.path : path as String,
      name: _zorphyCopyWithIdentical(name, _sentinel)
          ? _value.name
          : name as String?,
      middleware: middleware == null
          ? _value.middleware
          : middleware as List<Type>,
    );
  }
}

class ZfaRouteMockData {
  ZfaRouteMockData._();

  static ZfaRoute single({int seed = 0, int depth = 0}) {
    return ZfaRoute.fromTrusted(
      path: 'path-${seed}',
      name: 'name-${seed}',
      middleware: [],
    );
  }

  static ZfaRoute? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaRoute> list({int count = 10}) {
    return List<ZfaRoute>.generate(count, (index) => single(seed: index));
  }
}

class ZfaRouteWireFixtures {
  ZfaRouteWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaRouteMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('path'));
    maps.add(Map<String, Object?>.of(base)..['path'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['name'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['middleware'] = 'not-a-list');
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

/// Typed lenses over [ZfaRoute] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaRoute.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaRouteLenses {
  const ZfaRouteLenses();

  ZorphyLens<ZfaRoute, String> get path => const ZorphyLens<ZfaRoute, String>(
    path: ZfaRoute.pathPointer,
    get: _getPath,
    set: _setPath,
  );

  static String _getPath(ZfaRoute root) => root.path;

  static ZfaRoute _setPath(ZfaRoute root, String value) =>
      root.copyWith(path: value);

  ZorphyLens<ZfaRoute, String?> get name => const ZorphyLens<ZfaRoute, String?>(
    path: ZfaRoute.namePointer,
    get: _getName,
    set: _setName,
  );

  static String? _getName(ZfaRoute root) => root.name;

  static ZfaRoute _setName(ZfaRoute root, String? value) =>
      root.copyWith(name: value);

  ZorphyLens<ZfaRoute, List<Type>> get middleware =>
      const ZorphyLens<ZfaRoute, List<Type>>(
        path: ZfaRoute.middlewarePointer,
        get: _getMiddleware,
        set: _setMiddleware,
      );

  static List<Type> _getMiddleware(ZfaRoute root) => root.middleware;

  static ZfaRoute _setMiddleware(ZfaRoute root, List<Type> value) =>
      root.copyWith(middleware: value);
}

/// Typed field descriptors over [ZfaRoute] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaRouteFields.all`.
abstract final class ZfaRouteFields {
  static const ZorphyField<ZfaRoute, String> path =
      ZorphyField<ZfaRoute, String>(
        name: 'path',
        jsonKey: 'path',
        pointer: ZfaRoute.pathPointer,
        get: _getPath,
        set: _setPath,
      );

  static const ZorphyField<ZfaRoute, String?> name =
      ZorphyField<ZfaRoute, String?>(
        name: 'name',
        jsonKey: 'name',
        pointer: ZfaRoute.namePointer,
        get: _getName,
        set: _setName,
      );

  static const ZorphyField<ZfaRoute, List<Type>> middleware =
      ZorphyField<ZfaRoute, List<Type>>(
        name: 'middleware',
        jsonKey: 'middleware',
        pointer: ZfaRoute.middlewarePointer,
        get: _getMiddleware,
        set: _setMiddleware,
      );

  static final List<ZorphyField<ZfaRoute, Object?>> all = List.unmodifiable([
    path.asObject,
    name.asObject,
    middleware.asObject,
  ]);

  static String _getPath(ZfaRoute root) => root.path;

  static ZfaRoute _setPath(ZfaRoute root, String value) =>
      root.copyWith(path: value);

  static String? _getName(ZfaRoute root) => root.name;

  static ZfaRoute _setName(ZfaRoute root, String? value) =>
      root.copyWith(name: value);

  static List<Type> _getMiddleware(ZfaRoute root) => root.middleware;

  static ZfaRoute _setMiddleware(ZfaRoute root, List<Type> value) =>
      root.copyWith(middleware: value);
}

/// The reflection-free value descriptor for [ZfaRoute] (arrrrny/zorphy#1167).
final class _ZfaRouteDescriptor implements ZorphyValueDescriptor<ZfaRoute> {
  const _ZfaRouteDescriptor._();

  static final List<ZorphyDescriptorField<ZfaRoute, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaRoute, Object?>(
      'path',
      (entity) => entity.path,
      (entity, value) => entity.copyWith(path: value as String),
    )),
    (ZorphyDescriptorField<ZfaRoute, Object?>(
      'name',
      (entity) => entity.name,
      (entity, value) => entity.copyWith(name: value as String?),
    )),
    (ZorphyDescriptorField<ZfaRoute, Object?>(
      'middleware',
      (entity) => entity.middleware,
      (entity, value) => entity.copyWith(middleware: value as List<Type>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaRoute.pathPointer,
    ZfaRoute.namePointer,
    ZfaRoute.middlewarePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaRoute.pathPointer,
    ZfaRoute.namePointer,
    ZfaRoute.middlewarePointer,
  ];

  String get typeName {
    return 'ZfaRoute';
  }

  List<ZorphyDescriptorField<ZfaRoute, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaRoute, Object?>(
        'path',
        (entity) => entity.path,
        (entity, value) => entity.copyWith(path: value as String),
      ),
      ZorphyDescriptorField<ZfaRoute, Object?>(
        'name',
        (entity) => entity.name,
        (entity, value) => entity.copyWith(name: value as String?),
      ),
      ZorphyDescriptorField<ZfaRoute, Object?>(
        'middleware',
        (entity) => entity.middleware,
        (entity, value) => entity.copyWith(middleware: value as List<Type>),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaRoute entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaRoute> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaRoute.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaRoute, Object?>? fieldByPath(String jsonPointer) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaRoute, Object?>? _descriptorByPointer(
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
