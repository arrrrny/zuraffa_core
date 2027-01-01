// dart format width=80
part of 'zfa_route_state.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

final class ZfaRouteState
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaRouteState({
    required this.location,
    required this.path,
    required this.matchedLocation,
    this.pathParameters = const <String, String>{},
    this.queryParameters = const <String, String>{},
    this.windowId = 'main',
    this.tabId,
    this.profileId,
    this.ingress = ZfaRouteIngress.navigation,
    this.sourceUri,
  });

  ZfaRouteState.fromTrusted({
    required this.location,
    required this.path,
    required this.matchedLocation,
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    this.windowId = 'main',
    this.tabId,
    this.profileId,
    this.ingress = ZfaRouteIngress.navigation,
    this.sourceUri,
  }) : pathParameters = Map<String, String>.unmodifiable(pathParameters),
       queryParameters = Map<String, String>.unmodifiable(queryParameters);

  final String location;

  final String path;

  final String matchedLocation;

  final Map<String, String> pathParameters;

  final Map<String, String> queryParameters;

  final String windowId;

  final String? tabId;

  final String? profileId;

  final ZfaRouteIngress ingress;

  final String? sourceUri;

  static const ZfaRouteStateLenses lenses = ZfaRouteStateLenses();

  static const ZorphyValueDescriptor<ZfaRouteState> descriptor =
      _ZfaRouteStateDescriptor._();

  static const String locationPointer = '/location';

  static const String pathPointer = '/path';

  static const String matchedLocationPointer = '/matchedLocation';

  static const String pathParametersPointer = '/pathParameters';

  static const String queryParametersPointer = '/queryParameters';

  static const String windowIdPointer = '/windowId';

  static const String tabIdPointer = '/tabId';

  static const String profileIdPointer = '/profileId';

  static const String ingressPointer = '/ingress';

  static const String sourceUriPointer = '/sourceUri';

  ZfaRouteStateCopyWith get copyWith => _ZfaRouteStateCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaRouteState &&
        this.location == other.location &&
        this.path == other.path &&
        this.matchedLocation == other.matchedLocation &&
        ZorphyCollections.equals(this.pathParameters, other.pathParameters) &&
        ZorphyCollections.equals(this.queryParameters, other.queryParameters) &&
        this.windowId == other.windowId &&
        this.tabId == other.tabId &&
        this.profileId == other.profileId &&
        this.ingress == other.ingress &&
        this.sourceUri == other.sourceUri;
  }

  @override
  int get hashCode => Object.hashAll([
    location,
    path,
    matchedLocation,
    ZorphyCollections.hash(pathParameters),
    ZorphyCollections.hash(queryParameters),
    windowId,
    tabId,
    profileId,
    ingress,
    sourceUri,
  ]);

  @override
  String toString() =>
      'ZfaRouteState(location: ${location}, path: ${path}, matchedLocation: ${matchedLocation}, pathParameters: ${pathParameters}, queryParameters: ${queryParameters}, windowId: ${windowId}, tabId: ${tabId}, profileId: ${profileId}, ingress: ${ingress}, sourceUri: ${sourceUri})';

  static ZorphyBoundaryResult<ZfaRouteState> fromWire(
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
      return BoundaryErr<ZfaRouteState>(
        targetType: 'ZfaRouteState',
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
          'location',
          'path',
          'matchedLocation',
          'pathParameters',
          'queryParameters',
          'windowId',
          'tabId',
          'profileId',
          'ingress',
          'sourceUri',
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
    final Object? raw_location = rawMap['location'];
    final String? _location = _boundaryAs<String>(
      raw_location,
      locationPointer,
      violations,
    );
    final Object? raw_path = rawMap['path'];
    final String? _path = _boundaryAs<String>(
      raw_path,
      pathPointer,
      violations,
    );
    final Object? raw_matchedLocation = rawMap['matchedLocation'];
    final String? _matchedLocation = _boundaryAs<String>(
      raw_matchedLocation,
      matchedLocationPointer,
      violations,
    );
    final Object? raw_pathParameters = rawMap['pathParameters'];
    Map<String, String>? _pathParameters;
    if (rawMap.containsKey('pathParameters')) {
      final map_pathParameters = _boundaryObject(
        raw_pathParameters,
        pathParametersPointer,
        violations,
      );
      if (map_pathParameters != null) {
        final decoded_pathParameters = <String, String>{};
        for (final entry in map_pathParameters.entries) {
          final path_pathParameters =
              pathParametersPointer +
              '/' +
              ZorphyPatchWire.pointerToken(entry.key);
          final element_pathParameters = _boundaryAs<String>(
            map_pathParameters[entry.key],
            path_pathParameters,
            violations,
          );
          if (element_pathParameters != null) {
            decoded_pathParameters[entry.key] = element_pathParameters;
          }
        }
        _pathParameters = decoded_pathParameters;
      }
    }
    final Object? raw_queryParameters = rawMap['queryParameters'];
    Map<String, String>? _queryParameters;
    if (rawMap.containsKey('queryParameters')) {
      final map_queryParameters = _boundaryObject(
        raw_queryParameters,
        queryParametersPointer,
        violations,
      );
      if (map_queryParameters != null) {
        final decoded_queryParameters = <String, String>{};
        for (final entry in map_queryParameters.entries) {
          final path_queryParameters =
              queryParametersPointer +
              '/' +
              ZorphyPatchWire.pointerToken(entry.key);
          final element_queryParameters = _boundaryAs<String>(
            map_queryParameters[entry.key],
            path_queryParameters,
            violations,
          );
          if (element_queryParameters != null) {
            decoded_queryParameters[entry.key] = element_queryParameters;
          }
        }
        _queryParameters = decoded_queryParameters;
      }
    }
    final Object? raw_windowId = rawMap['windowId'];
    String? _windowId;
    if (rawMap.containsKey('windowId')) {
      _windowId = _boundaryAs<String>(
        raw_windowId,
        windowIdPointer,
        violations,
      );
    }
    final Object? raw_tabId = rawMap['tabId'];
    String? _tabId;
    if (raw_tabId != null) {
      _tabId = _boundaryAs<String>(raw_tabId, tabIdPointer, violations);
    }
    final Object? raw_profileId = rawMap['profileId'];
    String? _profileId;
    if (raw_profileId != null) {
      _profileId = _boundaryAs<String>(
        raw_profileId,
        profileIdPointer,
        violations,
      );
    }
    final Object? raw_ingress = rawMap['ingress'];
    ZfaRouteIngress? _ingress;
    if (rawMap.containsKey('ingress')) {
      _ingress = ZorphyPatchWire.enumByName<ZfaRouteIngress>(
        ZfaRouteIngress.values,
        raw_ingress,
        ingressPointer,
        violations,
      );
    }
    final Object? raw_sourceUri = rawMap['sourceUri'];
    String? _sourceUri;
    if (raw_sourceUri != null) {
      _sourceUri = _boundaryAs<String>(
        raw_sourceUri,
        sourceUriPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaRouteState>(
        targetType: 'ZfaRouteState',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaRouteState>(
      ZfaRouteState.fromTrusted(
        location: _location!,
        path: _path!,
        matchedLocation: _matchedLocation!,
        pathParameters: rawMap.containsKey('pathParameters')
            ? _pathParameters!
            : _zorphyDefault_pathParameters(),
        queryParameters: rawMap.containsKey('queryParameters')
            ? _queryParameters!
            : _zorphyDefault_queryParameters(),
        windowId: rawMap.containsKey('windowId')
            ? _windowId!
            : _zorphyDefault_windowId(),
        tabId: _tabId,
        profileId: _profileId,
        ingress: rawMap.containsKey('ingress')
            ? _ingress!
            : _zorphyDefault_ingress(),
        sourceUri: _sourceUri,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaRouteState',
      );
    }
    final map = <String, Object?>{};
    map['location'] = this.location;
    map['path'] = this.path;
    map['matchedLocation'] = this.matchedLocation;
    map['pathParameters'] = this.pathParameters;
    map['queryParameters'] = this.queryParameters;
    map['windowId'] = this.windowId;
    final _tabId = this.tabId;
    if (_tabId != null) {
      map['tabId'] = _tabId;
    }
    final _profileId = this.profileId;
    if (_profileId != null) {
      map['profileId'] = _profileId;
    }
    map['ingress'] = EnumName(this.ingress).name;
    final _sourceUri = this.sourceUri;
    if (_sourceUri != null) {
      map['sourceUri'] = _sourceUri;
    }
    return map;
  }

  static Map<String, String> _zorphyDefault_pathParameters() {
    return const <String, String>{};
  }

  static Map<String, String> _zorphyDefault_queryParameters() {
    return const <String, String>{};
  }

  static String _zorphyDefault_windowId() {
    return 'main';
  }

  static ZfaRouteIngress _zorphyDefault_ingress() {
    return ZfaRouteIngress.navigation;
  }

  static ZorphyBoundaryResult<ZfaRouteState> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaRouteState.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaRouteState].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaRouteState, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      locationPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: locationPointer,
        get: (root) => root.location,
        set: (root, value) => root.copyWith(location: value as String),
      ),
      pathPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: pathPointer,
        get: (root) => root.path,
        set: (root, value) => root.copyWith(path: value as String),
      ),
      matchedLocationPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: matchedLocationPointer,
        get: (root) => root.matchedLocation,
        set: (root, value) => root.copyWith(matchedLocation: value as String),
      ),
      pathParametersPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: pathParametersPointer,
        get: (root) => root.pathParameters,
        set: (root, value) =>
            root.copyWith(pathParameters: value as Map<String, String>),
      ),
      queryParametersPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: queryParametersPointer,
        get: (root) => root.queryParameters,
        set: (root, value) =>
            root.copyWith(queryParameters: value as Map<String, String>),
      ),
      windowIdPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: windowIdPointer,
        get: (root) => root.windowId,
        set: (root, value) => root.copyWith(windowId: value as String),
      ),
      tabIdPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: tabIdPointer,
        get: (root) => root.tabId,
        set: (root, value) => root.copyWith(tabId: value as String?),
      ),
      profileIdPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: profileIdPointer,
        get: (root) => root.profileId,
        set: (root, value) => root.copyWith(profileId: value as String?),
      ),
      ingressPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: ingressPointer,
        get: (root) => root.ingress,
        set: (root, value) => root.copyWith(ingress: value as ZfaRouteIngress),
      ),
      sourceUriPointer => ZorphyLens<ZfaRouteState, Object?>(
        path: sourceUriPointer,
        get: (root) => root.sourceUri,
        set: (root, value) => root.copyWith(sourceUri: value as String?),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaRouteStateCopyWith {
  ZfaRouteState call({
    String? location,
    String? path,
    String? matchedLocation,
    Map<String, String>? pathParameters,
    Map<String, String>? queryParameters,
    String? windowId,
    Object? tabId = _sentinel,
    Object? profileId = _sentinel,
    ZfaRouteIngress? ingress,
    Object? sourceUri = _sentinel,
  });
}

final class _ZfaRouteStateCopyWith implements ZfaRouteStateCopyWith {
  const _ZfaRouteStateCopyWith(this._value);

  final ZfaRouteState _value;

  @override
  ZfaRouteState call({
    Object? location,
    Object? path,
    Object? matchedLocation,
    Object? pathParameters,
    Object? queryParameters,
    Object? windowId,
    Object? tabId = _sentinel,
    Object? profileId = _sentinel,
    Object? ingress,
    Object? sourceUri = _sentinel,
  }) {
    _value;
    return ZfaRouteState.fromTrusted(
      location: location == null ? _value.location : location as String,
      path: path == null ? _value.path : path as String,
      matchedLocation: matchedLocation == null
          ? _value.matchedLocation
          : matchedLocation as String,
      pathParameters: pathParameters == null
          ? _value.pathParameters
          : pathParameters as Map<String, String>,
      queryParameters: queryParameters == null
          ? _value.queryParameters
          : queryParameters as Map<String, String>,
      windowId: windowId == null ? _value.windowId : windowId as String,
      tabId: _zorphyCopyWithIdentical(tabId, _sentinel)
          ? _value.tabId
          : tabId as String?,
      profileId: _zorphyCopyWithIdentical(profileId, _sentinel)
          ? _value.profileId
          : profileId as String?,
      ingress: ingress == null ? _value.ingress : ingress as ZfaRouteIngress,
      sourceUri: _zorphyCopyWithIdentical(sourceUri, _sentinel)
          ? _value.sourceUri
          : sourceUri as String?,
    );
  }
}

class ZfaRouteStateMockData {
  ZfaRouteStateMockData._();

  static ZfaRouteState single({int seed = 0, int depth = 0}) {
    return ZfaRouteState.fromTrusted(
      location: 'location-${seed}',
      path: 'path-${seed}',
      matchedLocation: 'matchedlocation-${seed}',
      pathParameters: {'pathparameters-${seed}': 'pathparameters-${seed}'},
      queryParameters: {'queryparameters-${seed}': 'queryparameters-${seed}'},
      windowId: 'windowid-${seed}',
      tabId: 'tabid-${seed}',
      profileId: 'profileid-${seed}',
      ingress: ZfaRouteIngress.values[seed % ZfaRouteIngress.values.length],
      sourceUri: 'sourceuri-${seed}',
    );
  }

  static ZfaRouteState? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaRouteState> list({int count = 10}) {
    return List<ZfaRouteState>.generate(count, (index) => single(seed: index));
  }
}

class ZfaRouteStateWireFixtures {
  ZfaRouteStateWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaRouteStateMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('location'));
    maps.add(Map<String, Object?>.of(base)..['location'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('path'));
    maps.add(Map<String, Object?>.of(base)..['path'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('matchedLocation'));
    maps.add(Map<String, Object?>.of(base)..['matchedLocation'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['pathParameters'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..['queryParameters'] = 'not-a-map');
    maps.add(Map<String, Object?>.of(base)..['windowId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['tabId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['profileId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['sourceUri'] = 12345);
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

/// Typed lenses over [ZfaRouteState] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaRouteState.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaRouteStateLenses {
  const ZfaRouteStateLenses();

  ZorphyLens<ZfaRouteState, String> get location =>
      const ZorphyLens<ZfaRouteState, String>(
        path: ZfaRouteState.locationPointer,
        get: _getLocation,
        set: _setLocation,
      );

  static String _getLocation(ZfaRouteState root) => root.location;

  static ZfaRouteState _setLocation(ZfaRouteState root, String value) =>
      root.copyWith(location: value);

  ZorphyLens<ZfaRouteState, String> get path =>
      const ZorphyLens<ZfaRouteState, String>(
        path: ZfaRouteState.pathPointer,
        get: _getPath,
        set: _setPath,
      );

  static String _getPath(ZfaRouteState root) => root.path;

  static ZfaRouteState _setPath(ZfaRouteState root, String value) =>
      root.copyWith(path: value);

  ZorphyLens<ZfaRouteState, String> get matchedLocation =>
      const ZorphyLens<ZfaRouteState, String>(
        path: ZfaRouteState.matchedLocationPointer,
        get: _getMatchedLocation,
        set: _setMatchedLocation,
      );

  static String _getMatchedLocation(ZfaRouteState root) => root.matchedLocation;

  static ZfaRouteState _setMatchedLocation(ZfaRouteState root, String value) =>
      root.copyWith(matchedLocation: value);

  ZorphyLens<ZfaRouteState, Map<String, String>> get pathParameters =>
      const ZorphyLens<ZfaRouteState, Map<String, String>>(
        path: ZfaRouteState.pathParametersPointer,
        get: _getPathParameters,
        set: _setPathParameters,
      );

  static Map<String, String> _getPathParameters(ZfaRouteState root) =>
      root.pathParameters;

  static ZfaRouteState _setPathParameters(
    ZfaRouteState root,
    Map<String, String> value,
  ) => root.copyWith(pathParameters: value);

  ZorphyLens<ZfaRouteState, Map<String, String>> get queryParameters =>
      const ZorphyLens<ZfaRouteState, Map<String, String>>(
        path: ZfaRouteState.queryParametersPointer,
        get: _getQueryParameters,
        set: _setQueryParameters,
      );

  static Map<String, String> _getQueryParameters(ZfaRouteState root) =>
      root.queryParameters;

  static ZfaRouteState _setQueryParameters(
    ZfaRouteState root,
    Map<String, String> value,
  ) => root.copyWith(queryParameters: value);

  ZorphyLens<ZfaRouteState, String> get windowId =>
      const ZorphyLens<ZfaRouteState, String>(
        path: ZfaRouteState.windowIdPointer,
        get: _getWindowId,
        set: _setWindowId,
      );

  static String _getWindowId(ZfaRouteState root) => root.windowId;

  static ZfaRouteState _setWindowId(ZfaRouteState root, String value) =>
      root.copyWith(windowId: value);

  ZorphyLens<ZfaRouteState, String?> get tabId =>
      const ZorphyLens<ZfaRouteState, String?>(
        path: ZfaRouteState.tabIdPointer,
        get: _getTabId,
        set: _setTabId,
      );

  static String? _getTabId(ZfaRouteState root) => root.tabId;

  static ZfaRouteState _setTabId(ZfaRouteState root, String? value) =>
      root.copyWith(tabId: value);

  ZorphyLens<ZfaRouteState, String?> get profileId =>
      const ZorphyLens<ZfaRouteState, String?>(
        path: ZfaRouteState.profileIdPointer,
        get: _getProfileId,
        set: _setProfileId,
      );

  static String? _getProfileId(ZfaRouteState root) => root.profileId;

  static ZfaRouteState _setProfileId(ZfaRouteState root, String? value) =>
      root.copyWith(profileId: value);

  ZorphyLens<ZfaRouteState, ZfaRouteIngress> get ingress =>
      const ZorphyLens<ZfaRouteState, ZfaRouteIngress>(
        path: ZfaRouteState.ingressPointer,
        get: _getIngress,
        set: _setIngress,
      );

  static ZfaRouteIngress _getIngress(ZfaRouteState root) => root.ingress;

  static ZfaRouteState _setIngress(ZfaRouteState root, ZfaRouteIngress value) =>
      root.copyWith(ingress: value);

  ZorphyLens<ZfaRouteState, String?> get sourceUri =>
      const ZorphyLens<ZfaRouteState, String?>(
        path: ZfaRouteState.sourceUriPointer,
        get: _getSourceUri,
        set: _setSourceUri,
      );

  static String? _getSourceUri(ZfaRouteState root) => root.sourceUri;

  static ZfaRouteState _setSourceUri(ZfaRouteState root, String? value) =>
      root.copyWith(sourceUri: value);
}

/// Typed field descriptors over [ZfaRouteState] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaRouteStateFields.all`.
abstract final class ZfaRouteStateFields {
  static const ZorphyField<ZfaRouteState, String> location =
      ZorphyField<ZfaRouteState, String>(
        name: 'location',
        jsonKey: 'location',
        pointer: ZfaRouteState.locationPointer,
        get: _getLocation,
        set: _setLocation,
      );

  static const ZorphyField<ZfaRouteState, String> path =
      ZorphyField<ZfaRouteState, String>(
        name: 'path',
        jsonKey: 'path',
        pointer: ZfaRouteState.pathPointer,
        get: _getPath,
        set: _setPath,
      );

  static const ZorphyField<ZfaRouteState, String> matchedLocation =
      ZorphyField<ZfaRouteState, String>(
        name: 'matchedLocation',
        jsonKey: 'matchedLocation',
        pointer: ZfaRouteState.matchedLocationPointer,
        get: _getMatchedLocation,
        set: _setMatchedLocation,
      );

  static const ZorphyField<ZfaRouteState, Map<String, String>> pathParameters =
      ZorphyField<ZfaRouteState, Map<String, String>>(
        name: 'pathParameters',
        jsonKey: 'pathParameters',
        pointer: ZfaRouteState.pathParametersPointer,
        get: _getPathParameters,
        set: _setPathParameters,
      );

  static const ZorphyField<ZfaRouteState, Map<String, String>> queryParameters =
      ZorphyField<ZfaRouteState, Map<String, String>>(
        name: 'queryParameters',
        jsonKey: 'queryParameters',
        pointer: ZfaRouteState.queryParametersPointer,
        get: _getQueryParameters,
        set: _setQueryParameters,
      );

  static const ZorphyField<ZfaRouteState, String> windowId =
      ZorphyField<ZfaRouteState, String>(
        name: 'windowId',
        jsonKey: 'windowId',
        pointer: ZfaRouteState.windowIdPointer,
        get: _getWindowId,
        set: _setWindowId,
      );

  static const ZorphyField<ZfaRouteState, String?> tabId =
      ZorphyField<ZfaRouteState, String?>(
        name: 'tabId',
        jsonKey: 'tabId',
        pointer: ZfaRouteState.tabIdPointer,
        get: _getTabId,
        set: _setTabId,
      );

  static const ZorphyField<ZfaRouteState, String?> profileId =
      ZorphyField<ZfaRouteState, String?>(
        name: 'profileId',
        jsonKey: 'profileId',
        pointer: ZfaRouteState.profileIdPointer,
        get: _getProfileId,
        set: _setProfileId,
      );

  static const ZorphyField<ZfaRouteState, ZfaRouteIngress> ingress =
      ZorphyField<ZfaRouteState, ZfaRouteIngress>(
        name: 'ingress',
        jsonKey: 'ingress',
        pointer: ZfaRouteState.ingressPointer,
        get: _getIngress,
        set: _setIngress,
      );

  static const ZorphyField<ZfaRouteState, String?> sourceUri =
      ZorphyField<ZfaRouteState, String?>(
        name: 'sourceUri',
        jsonKey: 'sourceUri',
        pointer: ZfaRouteState.sourceUriPointer,
        get: _getSourceUri,
        set: _setSourceUri,
      );

  static final List<ZorphyField<ZfaRouteState, Object?>> all =
      List.unmodifiable([
        location.asObject,
        path.asObject,
        matchedLocation.asObject,
        pathParameters.asObject,
        queryParameters.asObject,
        windowId.asObject,
        tabId.asObject,
        profileId.asObject,
        ingress.asObject,
        sourceUri.asObject,
      ]);

  static String _getLocation(ZfaRouteState root) => root.location;

  static ZfaRouteState _setLocation(ZfaRouteState root, String value) =>
      root.copyWith(location: value);

  static String _getPath(ZfaRouteState root) => root.path;

  static ZfaRouteState _setPath(ZfaRouteState root, String value) =>
      root.copyWith(path: value);

  static String _getMatchedLocation(ZfaRouteState root) => root.matchedLocation;

  static ZfaRouteState _setMatchedLocation(ZfaRouteState root, String value) =>
      root.copyWith(matchedLocation: value);

  static Map<String, String> _getPathParameters(ZfaRouteState root) =>
      root.pathParameters;

  static ZfaRouteState _setPathParameters(
    ZfaRouteState root,
    Map<String, String> value,
  ) => root.copyWith(pathParameters: value);

  static Map<String, String> _getQueryParameters(ZfaRouteState root) =>
      root.queryParameters;

  static ZfaRouteState _setQueryParameters(
    ZfaRouteState root,
    Map<String, String> value,
  ) => root.copyWith(queryParameters: value);

  static String _getWindowId(ZfaRouteState root) => root.windowId;

  static ZfaRouteState _setWindowId(ZfaRouteState root, String value) =>
      root.copyWith(windowId: value);

  static String? _getTabId(ZfaRouteState root) => root.tabId;

  static ZfaRouteState _setTabId(ZfaRouteState root, String? value) =>
      root.copyWith(tabId: value);

  static String? _getProfileId(ZfaRouteState root) => root.profileId;

  static ZfaRouteState _setProfileId(ZfaRouteState root, String? value) =>
      root.copyWith(profileId: value);

  static ZfaRouteIngress _getIngress(ZfaRouteState root) => root.ingress;

  static ZfaRouteState _setIngress(ZfaRouteState root, ZfaRouteIngress value) =>
      root.copyWith(ingress: value);

  static String? _getSourceUri(ZfaRouteState root) => root.sourceUri;

  static ZfaRouteState _setSourceUri(ZfaRouteState root, String? value) =>
      root.copyWith(sourceUri: value);
}

/// The reflection-free value descriptor for [ZfaRouteState] (arrrrny/zorphy#1167).
final class _ZfaRouteStateDescriptor
    implements ZorphyValueDescriptor<ZfaRouteState> {
  const _ZfaRouteStateDescriptor._();

  static final List<ZorphyDescriptorField<ZfaRouteState, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'location',
      (entity) => entity.location,
      (entity, value) => entity.copyWith(location: value as String),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'path',
      (entity) => entity.path,
      (entity, value) => entity.copyWith(path: value as String),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'matchedLocation',
      (entity) => entity.matchedLocation,
      (entity, value) => entity.copyWith(matchedLocation: value as String),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'pathParameters',
      (entity) => entity.pathParameters,
      (entity, value) =>
          entity.copyWith(pathParameters: value as Map<String, String>),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'queryParameters',
      (entity) => entity.queryParameters,
      (entity, value) =>
          entity.copyWith(queryParameters: value as Map<String, String>),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'windowId',
      (entity) => entity.windowId,
      (entity, value) => entity.copyWith(windowId: value as String),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'tabId',
      (entity) => entity.tabId,
      (entity, value) => entity.copyWith(tabId: value as String?),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'profileId',
      (entity) => entity.profileId,
      (entity, value) => entity.copyWith(profileId: value as String?),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'ingress',
      (entity) => entity.ingress,
      (entity, value) => entity.copyWith(ingress: value as ZfaRouteIngress),
    )),
    (ZorphyDescriptorField<ZfaRouteState, Object?>(
      'sourceUri',
      (entity) => entity.sourceUri,
      (entity, value) => entity.copyWith(sourceUri: value as String?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaRouteState.locationPointer,
    ZfaRouteState.pathPointer,
    ZfaRouteState.matchedLocationPointer,
    ZfaRouteState.pathParametersPointer,
    ZfaRouteState.queryParametersPointer,
    ZfaRouteState.windowIdPointer,
    ZfaRouteState.tabIdPointer,
    ZfaRouteState.profileIdPointer,
    ZfaRouteState.ingressPointer,
    ZfaRouteState.sourceUriPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaRouteState.locationPointer,
    ZfaRouteState.pathPointer,
    ZfaRouteState.matchedLocationPointer,
    ZfaRouteState.pathParametersPointer,
    ZfaRouteState.queryParametersPointer,
    ZfaRouteState.windowIdPointer,
    ZfaRouteState.tabIdPointer,
    ZfaRouteState.profileIdPointer,
    ZfaRouteState.ingressPointer,
    ZfaRouteState.sourceUriPointer,
  ];

  String get typeName {
    return 'ZfaRouteState';
  }

  List<ZorphyDescriptorField<ZfaRouteState, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'location',
        (entity) => entity.location,
        (entity, value) => entity.copyWith(location: value as String),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'path',
        (entity) => entity.path,
        (entity, value) => entity.copyWith(path: value as String),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'matchedLocation',
        (entity) => entity.matchedLocation,
        (entity, value) => entity.copyWith(matchedLocation: value as String),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'pathParameters',
        (entity) => entity.pathParameters,
        (entity, value) =>
            entity.copyWith(pathParameters: value as Map<String, String>),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'queryParameters',
        (entity) => entity.queryParameters,
        (entity, value) =>
            entity.copyWith(queryParameters: value as Map<String, String>),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'windowId',
        (entity) => entity.windowId,
        (entity, value) => entity.copyWith(windowId: value as String),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'tabId',
        (entity) => entity.tabId,
        (entity, value) => entity.copyWith(tabId: value as String?),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'profileId',
        (entity) => entity.profileId,
        (entity, value) => entity.copyWith(profileId: value as String?),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'ingress',
        (entity) => entity.ingress,
        (entity, value) => entity.copyWith(ingress: value as ZfaRouteIngress),
      ),
      ZorphyDescriptorField<ZfaRouteState, Object?>(
        'sourceUri',
        (entity) => entity.sourceUri,
        (entity, value) => entity.copyWith(sourceUri: value as String?),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaRouteState entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaRouteState> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaRouteState.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaRouteState, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaRouteState, Object?>? _descriptorByPointer(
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
