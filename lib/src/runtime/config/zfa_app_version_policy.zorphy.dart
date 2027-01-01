// dart format width=80
part of 'zfa_app_version_policy.dart';

// ignore_for_file: type=lint
final class ZfaAppVersionPolicy
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaAppVersionPolicy({
    this.minimumSupportedVersion = '',
    this.latestVersion = '',
    this.storeUrl = '',
    this.storeUrlsByCountry = const <String, String>{},
    this.maintenance = false,
    this.maintenanceCountries = const <String>[],
    this.softUpgradeMessageKey = 'app.version.soft_upgrade',
    this.forceUpgradeMessageKey = 'app.version.force_upgrade',
    this.maintenanceMessageKey = 'app.version.maintenance',
  });

  ZfaAppVersionPolicy.fromTrusted({
    this.minimumSupportedVersion = '',
    this.latestVersion = '',
    this.storeUrl = '',
    Map<String, String> storeUrlsByCountry = const <String, String>{},
    this.maintenance = false,
    List<String> maintenanceCountries = const <String>[],
    this.softUpgradeMessageKey = 'app.version.soft_upgrade',
    this.forceUpgradeMessageKey = 'app.version.force_upgrade',
    this.maintenanceMessageKey = 'app.version.maintenance',
  }) : storeUrlsByCountry = Map<String, String>.unmodifiable(
         storeUrlsByCountry,
       ),
       maintenanceCountries = List<String>.unmodifiable(maintenanceCountries);

  final String minimumSupportedVersion;

  final String latestVersion;

  final String storeUrl;

  final Map<String, String> storeUrlsByCountry;

  final bool maintenance;

  final List<String> maintenanceCountries;

  final String softUpgradeMessageKey;

  final String forceUpgradeMessageKey;

  final String maintenanceMessageKey;

  static const ZfaAppVersionPolicyLenses lenses = ZfaAppVersionPolicyLenses();

  static const ZorphyValueDescriptor<ZfaAppVersionPolicy> descriptor =
      _ZfaAppVersionPolicyDescriptor._();

  static const String minimumSupportedVersionPointer =
      '/minimumSupportedVersion';

  static const String latestVersionPointer = '/latestVersion';

  static const String storeUrlPointer = '/storeUrl';

  static const String storeUrlsByCountryPointer = '/storeUrlsByCountry';

  static const String maintenancePointer = '/maintenance';

  static const String maintenanceCountriesPointer = '/maintenanceCountries';

  static const String softUpgradeMessageKeyPointer = '/softUpgradeMessageKey';

  static const String forceUpgradeMessageKeyPointer = '/forceUpgradeMessageKey';

  static const String maintenanceMessageKeyPointer = '/maintenanceMessageKey';

  ZfaAppVersionPolicyCopyWith get copyWith =>
      _ZfaAppVersionPolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaAppVersionPolicy &&
        this.minimumSupportedVersion == other.minimumSupportedVersion &&
        this.latestVersion == other.latestVersion &&
        this.storeUrl == other.storeUrl &&
        ZorphyCollections.equals(
          this.storeUrlsByCountry,
          other.storeUrlsByCountry,
        ) &&
        this.maintenance == other.maintenance &&
        ZorphyCollections.equals(
          this.maintenanceCountries,
          other.maintenanceCountries,
        ) &&
        this.softUpgradeMessageKey == other.softUpgradeMessageKey &&
        this.forceUpgradeMessageKey == other.forceUpgradeMessageKey &&
        this.maintenanceMessageKey == other.maintenanceMessageKey;
  }

  @override
  int get hashCode => Object.hashAll([
    minimumSupportedVersion,
    latestVersion,
    storeUrl,
    ZorphyCollections.hash(storeUrlsByCountry),
    maintenance,
    ZorphyCollections.hash(maintenanceCountries),
    softUpgradeMessageKey,
    forceUpgradeMessageKey,
    maintenanceMessageKey,
  ]);

  @override
  String toString() =>
      'ZfaAppVersionPolicy(minimumSupportedVersion: ${minimumSupportedVersion}, latestVersion: ${latestVersion}, storeUrl: ${storeUrl}, storeUrlsByCountry: ${storeUrlsByCountry}, maintenance: ${maintenance}, maintenanceCountries: ${maintenanceCountries}, softUpgradeMessageKey: ${softUpgradeMessageKey}, forceUpgradeMessageKey: ${forceUpgradeMessageKey}, maintenanceMessageKey: ${maintenanceMessageKey})';

  static ZorphyBoundaryResult<ZfaAppVersionPolicy> fromWire(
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
      return BoundaryErr<ZfaAppVersionPolicy>(
        targetType: 'ZfaAppVersionPolicy',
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
          'minimumSupportedVersion',
          'latestVersion',
          'storeUrl',
          'storeUrlsByCountry',
          'maintenance',
          'maintenanceCountries',
          'softUpgradeMessageKey',
          'forceUpgradeMessageKey',
          'maintenanceMessageKey',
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
    final Object? raw_minimumSupportedVersion =
        rawMap['minimumSupportedVersion'];
    String? _minimumSupportedVersion;
    if (rawMap.containsKey('minimumSupportedVersion')) {
      _minimumSupportedVersion = _boundaryAs<String>(
        raw_minimumSupportedVersion,
        minimumSupportedVersionPointer,
        violations,
      );
    }
    final Object? raw_latestVersion = rawMap['latestVersion'];
    String? _latestVersion;
    if (rawMap.containsKey('latestVersion')) {
      _latestVersion = _boundaryAs<String>(
        raw_latestVersion,
        latestVersionPointer,
        violations,
      );
    }
    final Object? raw_storeUrl = rawMap['storeUrl'];
    String? _storeUrl;
    if (rawMap.containsKey('storeUrl')) {
      _storeUrl = _boundaryAs<String>(
        raw_storeUrl,
        storeUrlPointer,
        violations,
      );
    }
    final Object? raw_storeUrlsByCountry = rawMap['storeUrlsByCountry'];
    Map<String, String>? _storeUrlsByCountry;
    if (rawMap.containsKey('storeUrlsByCountry')) {
      final map_storeUrlsByCountry = _boundaryObject(
        raw_storeUrlsByCountry,
        storeUrlsByCountryPointer,
        violations,
      );
      if (map_storeUrlsByCountry != null) {
        final decoded_storeUrlsByCountry = <String, String>{};
        for (final entry in map_storeUrlsByCountry.entries) {
          final path_storeUrlsByCountry =
              storeUrlsByCountryPointer +
              '/' +
              ZorphyPatchWire.pointerToken(entry.key);
          final element_storeUrlsByCountry = _boundaryAs<String>(
            map_storeUrlsByCountry[entry.key],
            path_storeUrlsByCountry,
            violations,
          );
          if (element_storeUrlsByCountry != null) {
            decoded_storeUrlsByCountry[entry.key] = element_storeUrlsByCountry;
          }
        }
        _storeUrlsByCountry = decoded_storeUrlsByCountry;
      }
    }
    final Object? raw_maintenance = rawMap['maintenance'];
    bool? _maintenance;
    if (rawMap.containsKey('maintenance')) {
      _maintenance = _boundaryAs<bool>(
        raw_maintenance,
        maintenancePointer,
        violations,
      );
    }
    final Object? raw_maintenanceCountries = rawMap['maintenanceCountries'];
    List<String>? _maintenanceCountries;
    if (rawMap.containsKey('maintenanceCountries')) {
      final list_maintenanceCountries = _boundaryList(
        raw_maintenanceCountries,
        maintenanceCountriesPointer,
        violations,
      );
      if (list_maintenanceCountries != null) {
        final decoded_maintenanceCountries = <String>[];
        for (var i = 0; i < list_maintenanceCountries.length; i++) {
          final path_maintenanceCountries =
              maintenanceCountriesPointer + '[$i]';
          final element_maintenanceCountries = _boundaryAs<String>(
            list_maintenanceCountries[i],
            path_maintenanceCountries,
            violations,
          );
          if (element_maintenanceCountries != null) {
            decoded_maintenanceCountries.add(element_maintenanceCountries);
          }
        }
        _maintenanceCountries = decoded_maintenanceCountries;
      }
    }
    final Object? raw_softUpgradeMessageKey = rawMap['softUpgradeMessageKey'];
    String? _softUpgradeMessageKey;
    if (rawMap.containsKey('softUpgradeMessageKey')) {
      _softUpgradeMessageKey = _boundaryAs<String>(
        raw_softUpgradeMessageKey,
        softUpgradeMessageKeyPointer,
        violations,
      );
    }
    final Object? raw_forceUpgradeMessageKey = rawMap['forceUpgradeMessageKey'];
    String? _forceUpgradeMessageKey;
    if (rawMap.containsKey('forceUpgradeMessageKey')) {
      _forceUpgradeMessageKey = _boundaryAs<String>(
        raw_forceUpgradeMessageKey,
        forceUpgradeMessageKeyPointer,
        violations,
      );
    }
    final Object? raw_maintenanceMessageKey = rawMap['maintenanceMessageKey'];
    String? _maintenanceMessageKey;
    if (rawMap.containsKey('maintenanceMessageKey')) {
      _maintenanceMessageKey = _boundaryAs<String>(
        raw_maintenanceMessageKey,
        maintenanceMessageKeyPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaAppVersionPolicy>(
        targetType: 'ZfaAppVersionPolicy',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaAppVersionPolicy>(
      ZfaAppVersionPolicy.fromTrusted(
        minimumSupportedVersion: rawMap.containsKey('minimumSupportedVersion')
            ? _minimumSupportedVersion!
            : _zorphyDefault_minimumSupportedVersion(),
        latestVersion: rawMap.containsKey('latestVersion')
            ? _latestVersion!
            : _zorphyDefault_latestVersion(),
        storeUrl: rawMap.containsKey('storeUrl')
            ? _storeUrl!
            : _zorphyDefault_storeUrl(),
        storeUrlsByCountry: rawMap.containsKey('storeUrlsByCountry')
            ? _storeUrlsByCountry!
            : _zorphyDefault_storeUrlsByCountry(),
        maintenance: rawMap.containsKey('maintenance')
            ? _maintenance!
            : _zorphyDefault_maintenance(),
        maintenanceCountries: rawMap.containsKey('maintenanceCountries')
            ? _maintenanceCountries!
            : _zorphyDefault_maintenanceCountries(),
        softUpgradeMessageKey: rawMap.containsKey('softUpgradeMessageKey')
            ? _softUpgradeMessageKey!
            : _zorphyDefault_softUpgradeMessageKey(),
        forceUpgradeMessageKey: rawMap.containsKey('forceUpgradeMessageKey')
            ? _forceUpgradeMessageKey!
            : _zorphyDefault_forceUpgradeMessageKey(),
        maintenanceMessageKey: rawMap.containsKey('maintenanceMessageKey')
            ? _maintenanceMessageKey!
            : _zorphyDefault_maintenanceMessageKey(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaAppVersionPolicy',
      );
    }
    final map = <String, Object?>{};
    map['minimumSupportedVersion'] = this.minimumSupportedVersion;
    map['latestVersion'] = this.latestVersion;
    map['storeUrl'] = this.storeUrl;
    map['storeUrlsByCountry'] = this.storeUrlsByCountry;
    map['maintenance'] = this.maintenance;
    map['maintenanceCountries'] = this.maintenanceCountries;
    map['softUpgradeMessageKey'] = this.softUpgradeMessageKey;
    map['forceUpgradeMessageKey'] = this.forceUpgradeMessageKey;
    map['maintenanceMessageKey'] = this.maintenanceMessageKey;
    return map;
  }

  static String _zorphyDefault_minimumSupportedVersion() {
    return '';
  }

  static String _zorphyDefault_latestVersion() {
    return '';
  }

  static String _zorphyDefault_storeUrl() {
    return '';
  }

  static Map<String, String> _zorphyDefault_storeUrlsByCountry() {
    return const <String, String>{};
  }

  static bool _zorphyDefault_maintenance() {
    return false;
  }

  static List<String> _zorphyDefault_maintenanceCountries() {
    return const <String>[];
  }

  static String _zorphyDefault_softUpgradeMessageKey() {
    return 'app.version.soft_upgrade';
  }

  static String _zorphyDefault_forceUpgradeMessageKey() {
    return 'app.version.force_upgrade';
  }

  static String _zorphyDefault_maintenanceMessageKey() {
    return 'app.version.maintenance';
  }

  static ZorphyBoundaryResult<ZfaAppVersionPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaAppVersionPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaAppVersionPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaAppVersionPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      minimumSupportedVersionPointer =>
        ZorphyLens<ZfaAppVersionPolicy, Object?>(
          path: minimumSupportedVersionPointer,
          get: (root) => root.minimumSupportedVersion,
          set: (root, value) =>
              root.copyWith(minimumSupportedVersion: value as String),
        ),
      latestVersionPointer => ZorphyLens<ZfaAppVersionPolicy, Object?>(
        path: latestVersionPointer,
        get: (root) => root.latestVersion,
        set: (root, value) => root.copyWith(latestVersion: value as String),
      ),
      storeUrlPointer => ZorphyLens<ZfaAppVersionPolicy, Object?>(
        path: storeUrlPointer,
        get: (root) => root.storeUrl,
        set: (root, value) => root.copyWith(storeUrl: value as String),
      ),
      storeUrlsByCountryPointer => ZorphyLens<ZfaAppVersionPolicy, Object?>(
        path: storeUrlsByCountryPointer,
        get: (root) => root.storeUrlsByCountry,
        set: (root, value) =>
            root.copyWith(storeUrlsByCountry: value as Map<String, String>),
      ),
      maintenancePointer => ZorphyLens<ZfaAppVersionPolicy, Object?>(
        path: maintenancePointer,
        get: (root) => root.maintenance,
        set: (root, value) => root.copyWith(maintenance: value as bool),
      ),
      maintenanceCountriesPointer => ZorphyLens<ZfaAppVersionPolicy, Object?>(
        path: maintenanceCountriesPointer,
        get: (root) => root.maintenanceCountries,
        set: (root, value) =>
            root.copyWith(maintenanceCountries: value as List<String>),
      ),
      softUpgradeMessageKeyPointer => ZorphyLens<ZfaAppVersionPolicy, Object?>(
        path: softUpgradeMessageKeyPointer,
        get: (root) => root.softUpgradeMessageKey,
        set: (root, value) =>
            root.copyWith(softUpgradeMessageKey: value as String),
      ),
      forceUpgradeMessageKeyPointer => ZorphyLens<ZfaAppVersionPolicy, Object?>(
        path: forceUpgradeMessageKeyPointer,
        get: (root) => root.forceUpgradeMessageKey,
        set: (root, value) =>
            root.copyWith(forceUpgradeMessageKey: value as String),
      ),
      maintenanceMessageKeyPointer => ZorphyLens<ZfaAppVersionPolicy, Object?>(
        path: maintenanceMessageKeyPointer,
        get: (root) => root.maintenanceMessageKey,
        set: (root, value) =>
            root.copyWith(maintenanceMessageKey: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaAppVersionPolicyCopyWith {
  ZfaAppVersionPolicy call({
    String? minimumSupportedVersion,
    String? latestVersion,
    String? storeUrl,
    Map<String, String>? storeUrlsByCountry,
    bool? maintenance,
    List<String>? maintenanceCountries,
    String? softUpgradeMessageKey,
    String? forceUpgradeMessageKey,
    String? maintenanceMessageKey,
  });
}

final class _ZfaAppVersionPolicyCopyWith
    implements ZfaAppVersionPolicyCopyWith {
  const _ZfaAppVersionPolicyCopyWith(this._value);

  final ZfaAppVersionPolicy _value;

  @override
  ZfaAppVersionPolicy call({
    Object? minimumSupportedVersion,
    Object? latestVersion,
    Object? storeUrl,
    Object? storeUrlsByCountry,
    Object? maintenance,
    Object? maintenanceCountries,
    Object? softUpgradeMessageKey,
    Object? forceUpgradeMessageKey,
    Object? maintenanceMessageKey,
  }) {
    _value;
    return ZfaAppVersionPolicy.fromTrusted(
      minimumSupportedVersion: minimumSupportedVersion == null
          ? _value.minimumSupportedVersion
          : minimumSupportedVersion as String,
      latestVersion: latestVersion == null
          ? _value.latestVersion
          : latestVersion as String,
      storeUrl: storeUrl == null ? _value.storeUrl : storeUrl as String,
      storeUrlsByCountry: storeUrlsByCountry == null
          ? _value.storeUrlsByCountry
          : storeUrlsByCountry as Map<String, String>,
      maintenance: maintenance == null
          ? _value.maintenance
          : maintenance as bool,
      maintenanceCountries: maintenanceCountries == null
          ? _value.maintenanceCountries
          : maintenanceCountries as List<String>,
      softUpgradeMessageKey: softUpgradeMessageKey == null
          ? _value.softUpgradeMessageKey
          : softUpgradeMessageKey as String,
      forceUpgradeMessageKey: forceUpgradeMessageKey == null
          ? _value.forceUpgradeMessageKey
          : forceUpgradeMessageKey as String,
      maintenanceMessageKey: maintenanceMessageKey == null
          ? _value.maintenanceMessageKey
          : maintenanceMessageKey as String,
    );
  }
}

class ZfaAppVersionPolicyMockData {
  ZfaAppVersionPolicyMockData._();

  static ZfaAppVersionPolicy single({int seed = 0, int depth = 0}) {
    return ZfaAppVersionPolicy.fromTrusted(
      minimumSupportedVersion: 'minimumsupportedversion-${seed}',
      latestVersion: 'latestversion-${seed}',
      storeUrl: 'storeurl-${seed}',
      storeUrlsByCountry: {
        'storeurlsbycountry-${seed}': 'storeurlsbycountry-${seed}',
      },
      maintenance: (seed + 75) % 2 == 0,
      maintenanceCountries: ['maintenancecountries-${seed}'],
      softUpgradeMessageKey: 'softupgrademessagekey-${seed}',
      forceUpgradeMessageKey: 'forceupgrademessagekey-${seed}',
      maintenanceMessageKey: 'maintenancemessagekey-${seed}',
    );
  }

  static ZfaAppVersionPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaAppVersionPolicy> list({int count = 10}) {
    return List<ZfaAppVersionPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaAppVersionPolicyWireFixtures {
  ZfaAppVersionPolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaAppVersionPolicyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(
      Map<String, Object?>.of(base)..['minimumSupportedVersion'] = 12345,
    );
    maps.add(Map<String, Object?>.of(base)..['latestVersion'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['storeUrl'] = 12345);
    maps.add(
      Map<String, Object?>.of(base)..['storeUrlsByCountry'] = 'not-a-map',
    );
    maps.add(Map<String, Object?>.of(base)..['maintenance'] = 'not-a-bool');
    maps.add(
      Map<String, Object?>.of(base)..['maintenanceCountries'] = 'not-a-list',
    );
    maps.add(Map<String, Object?>.of(base)..['softUpgradeMessageKey'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['forceUpgradeMessageKey'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['maintenanceMessageKey'] = 12345);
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

/// Typed lenses over [ZfaAppVersionPolicy] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaAppVersionPolicy.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaAppVersionPolicyLenses {
  const ZfaAppVersionPolicyLenses();

  ZorphyLens<ZfaAppVersionPolicy, String> get minimumSupportedVersion =>
      const ZorphyLens<ZfaAppVersionPolicy, String>(
        path: ZfaAppVersionPolicy.minimumSupportedVersionPointer,
        get: _getMinimumSupportedVersion,
        set: _setMinimumSupportedVersion,
      );

  static String _getMinimumSupportedVersion(ZfaAppVersionPolicy root) =>
      root.minimumSupportedVersion;

  static ZfaAppVersionPolicy _setMinimumSupportedVersion(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(minimumSupportedVersion: value);

  ZorphyLens<ZfaAppVersionPolicy, String> get latestVersion =>
      const ZorphyLens<ZfaAppVersionPolicy, String>(
        path: ZfaAppVersionPolicy.latestVersionPointer,
        get: _getLatestVersion,
        set: _setLatestVersion,
      );

  static String _getLatestVersion(ZfaAppVersionPolicy root) =>
      root.latestVersion;

  static ZfaAppVersionPolicy _setLatestVersion(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(latestVersion: value);

  ZorphyLens<ZfaAppVersionPolicy, String> get storeUrl =>
      const ZorphyLens<ZfaAppVersionPolicy, String>(
        path: ZfaAppVersionPolicy.storeUrlPointer,
        get: _getStoreUrl,
        set: _setStoreUrl,
      );

  static String _getStoreUrl(ZfaAppVersionPolicy root) => root.storeUrl;

  static ZfaAppVersionPolicy _setStoreUrl(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(storeUrl: value);

  ZorphyLens<ZfaAppVersionPolicy, Map<String, String>> get storeUrlsByCountry =>
      const ZorphyLens<ZfaAppVersionPolicy, Map<String, String>>(
        path: ZfaAppVersionPolicy.storeUrlsByCountryPointer,
        get: _getStoreUrlsByCountry,
        set: _setStoreUrlsByCountry,
      );

  static Map<String, String> _getStoreUrlsByCountry(ZfaAppVersionPolicy root) =>
      root.storeUrlsByCountry;

  static ZfaAppVersionPolicy _setStoreUrlsByCountry(
    ZfaAppVersionPolicy root,
    Map<String, String> value,
  ) => root.copyWith(storeUrlsByCountry: value);

  ZorphyLens<ZfaAppVersionPolicy, bool> get maintenance =>
      const ZorphyLens<ZfaAppVersionPolicy, bool>(
        path: ZfaAppVersionPolicy.maintenancePointer,
        get: _getMaintenance,
        set: _setMaintenance,
      );

  static bool _getMaintenance(ZfaAppVersionPolicy root) => root.maintenance;

  static ZfaAppVersionPolicy _setMaintenance(
    ZfaAppVersionPolicy root,
    bool value,
  ) => root.copyWith(maintenance: value);

  ZorphyLens<ZfaAppVersionPolicy, List<String>> get maintenanceCountries =>
      const ZorphyLens<ZfaAppVersionPolicy, List<String>>(
        path: ZfaAppVersionPolicy.maintenanceCountriesPointer,
        get: _getMaintenanceCountries,
        set: _setMaintenanceCountries,
      );

  static List<String> _getMaintenanceCountries(ZfaAppVersionPolicy root) =>
      root.maintenanceCountries;

  static ZfaAppVersionPolicy _setMaintenanceCountries(
    ZfaAppVersionPolicy root,
    List<String> value,
  ) => root.copyWith(maintenanceCountries: value);

  ZorphyLens<ZfaAppVersionPolicy, String> get softUpgradeMessageKey =>
      const ZorphyLens<ZfaAppVersionPolicy, String>(
        path: ZfaAppVersionPolicy.softUpgradeMessageKeyPointer,
        get: _getSoftUpgradeMessageKey,
        set: _setSoftUpgradeMessageKey,
      );

  static String _getSoftUpgradeMessageKey(ZfaAppVersionPolicy root) =>
      root.softUpgradeMessageKey;

  static ZfaAppVersionPolicy _setSoftUpgradeMessageKey(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(softUpgradeMessageKey: value);

  ZorphyLens<ZfaAppVersionPolicy, String> get forceUpgradeMessageKey =>
      const ZorphyLens<ZfaAppVersionPolicy, String>(
        path: ZfaAppVersionPolicy.forceUpgradeMessageKeyPointer,
        get: _getForceUpgradeMessageKey,
        set: _setForceUpgradeMessageKey,
      );

  static String _getForceUpgradeMessageKey(ZfaAppVersionPolicy root) =>
      root.forceUpgradeMessageKey;

  static ZfaAppVersionPolicy _setForceUpgradeMessageKey(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(forceUpgradeMessageKey: value);

  ZorphyLens<ZfaAppVersionPolicy, String> get maintenanceMessageKey =>
      const ZorphyLens<ZfaAppVersionPolicy, String>(
        path: ZfaAppVersionPolicy.maintenanceMessageKeyPointer,
        get: _getMaintenanceMessageKey,
        set: _setMaintenanceMessageKey,
      );

  static String _getMaintenanceMessageKey(ZfaAppVersionPolicy root) =>
      root.maintenanceMessageKey;

  static ZfaAppVersionPolicy _setMaintenanceMessageKey(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(maintenanceMessageKey: value);
}

/// Typed field descriptors over [ZfaAppVersionPolicy] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaAppVersionPolicyFields.all`.
abstract final class ZfaAppVersionPolicyFields {
  static const ZorphyField<ZfaAppVersionPolicy, String>
  minimumSupportedVersion = ZorphyField<ZfaAppVersionPolicy, String>(
    name: 'minimumSupportedVersion',
    jsonKey: 'minimumSupportedVersion',
    pointer: ZfaAppVersionPolicy.minimumSupportedVersionPointer,
    get: _getMinimumSupportedVersion,
    set: _setMinimumSupportedVersion,
  );

  static const ZorphyField<ZfaAppVersionPolicy, String> latestVersion =
      ZorphyField<ZfaAppVersionPolicy, String>(
        name: 'latestVersion',
        jsonKey: 'latestVersion',
        pointer: ZfaAppVersionPolicy.latestVersionPointer,
        get: _getLatestVersion,
        set: _setLatestVersion,
      );

  static const ZorphyField<ZfaAppVersionPolicy, String> storeUrl =
      ZorphyField<ZfaAppVersionPolicy, String>(
        name: 'storeUrl',
        jsonKey: 'storeUrl',
        pointer: ZfaAppVersionPolicy.storeUrlPointer,
        get: _getStoreUrl,
        set: _setStoreUrl,
      );

  static const ZorphyField<ZfaAppVersionPolicy, Map<String, String>>
  storeUrlsByCountry = ZorphyField<ZfaAppVersionPolicy, Map<String, String>>(
    name: 'storeUrlsByCountry',
    jsonKey: 'storeUrlsByCountry',
    pointer: ZfaAppVersionPolicy.storeUrlsByCountryPointer,
    get: _getStoreUrlsByCountry,
    set: _setStoreUrlsByCountry,
  );

  static const ZorphyField<ZfaAppVersionPolicy, bool> maintenance =
      ZorphyField<ZfaAppVersionPolicy, bool>(
        name: 'maintenance',
        jsonKey: 'maintenance',
        pointer: ZfaAppVersionPolicy.maintenancePointer,
        get: _getMaintenance,
        set: _setMaintenance,
      );

  static const ZorphyField<ZfaAppVersionPolicy, List<String>>
  maintenanceCountries = ZorphyField<ZfaAppVersionPolicy, List<String>>(
    name: 'maintenanceCountries',
    jsonKey: 'maintenanceCountries',
    pointer: ZfaAppVersionPolicy.maintenanceCountriesPointer,
    get: _getMaintenanceCountries,
    set: _setMaintenanceCountries,
  );

  static const ZorphyField<ZfaAppVersionPolicy, String> softUpgradeMessageKey =
      ZorphyField<ZfaAppVersionPolicy, String>(
        name: 'softUpgradeMessageKey',
        jsonKey: 'softUpgradeMessageKey',
        pointer: ZfaAppVersionPolicy.softUpgradeMessageKeyPointer,
        get: _getSoftUpgradeMessageKey,
        set: _setSoftUpgradeMessageKey,
      );

  static const ZorphyField<ZfaAppVersionPolicy, String> forceUpgradeMessageKey =
      ZorphyField<ZfaAppVersionPolicy, String>(
        name: 'forceUpgradeMessageKey',
        jsonKey: 'forceUpgradeMessageKey',
        pointer: ZfaAppVersionPolicy.forceUpgradeMessageKeyPointer,
        get: _getForceUpgradeMessageKey,
        set: _setForceUpgradeMessageKey,
      );

  static const ZorphyField<ZfaAppVersionPolicy, String> maintenanceMessageKey =
      ZorphyField<ZfaAppVersionPolicy, String>(
        name: 'maintenanceMessageKey',
        jsonKey: 'maintenanceMessageKey',
        pointer: ZfaAppVersionPolicy.maintenanceMessageKeyPointer,
        get: _getMaintenanceMessageKey,
        set: _setMaintenanceMessageKey,
      );

  static final List<ZorphyField<ZfaAppVersionPolicy, Object?>> all =
      List.unmodifiable([
        minimumSupportedVersion.asObject,
        latestVersion.asObject,
        storeUrl.asObject,
        storeUrlsByCountry.asObject,
        maintenance.asObject,
        maintenanceCountries.asObject,
        softUpgradeMessageKey.asObject,
        forceUpgradeMessageKey.asObject,
        maintenanceMessageKey.asObject,
      ]);

  static String _getMinimumSupportedVersion(ZfaAppVersionPolicy root) =>
      root.minimumSupportedVersion;

  static ZfaAppVersionPolicy _setMinimumSupportedVersion(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(minimumSupportedVersion: value);

  static String _getLatestVersion(ZfaAppVersionPolicy root) =>
      root.latestVersion;

  static ZfaAppVersionPolicy _setLatestVersion(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(latestVersion: value);

  static String _getStoreUrl(ZfaAppVersionPolicy root) => root.storeUrl;

  static ZfaAppVersionPolicy _setStoreUrl(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(storeUrl: value);

  static Map<String, String> _getStoreUrlsByCountry(ZfaAppVersionPolicy root) =>
      root.storeUrlsByCountry;

  static ZfaAppVersionPolicy _setStoreUrlsByCountry(
    ZfaAppVersionPolicy root,
    Map<String, String> value,
  ) => root.copyWith(storeUrlsByCountry: value);

  static bool _getMaintenance(ZfaAppVersionPolicy root) => root.maintenance;

  static ZfaAppVersionPolicy _setMaintenance(
    ZfaAppVersionPolicy root,
    bool value,
  ) => root.copyWith(maintenance: value);

  static List<String> _getMaintenanceCountries(ZfaAppVersionPolicy root) =>
      root.maintenanceCountries;

  static ZfaAppVersionPolicy _setMaintenanceCountries(
    ZfaAppVersionPolicy root,
    List<String> value,
  ) => root.copyWith(maintenanceCountries: value);

  static String _getSoftUpgradeMessageKey(ZfaAppVersionPolicy root) =>
      root.softUpgradeMessageKey;

  static ZfaAppVersionPolicy _setSoftUpgradeMessageKey(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(softUpgradeMessageKey: value);

  static String _getForceUpgradeMessageKey(ZfaAppVersionPolicy root) =>
      root.forceUpgradeMessageKey;

  static ZfaAppVersionPolicy _setForceUpgradeMessageKey(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(forceUpgradeMessageKey: value);

  static String _getMaintenanceMessageKey(ZfaAppVersionPolicy root) =>
      root.maintenanceMessageKey;

  static ZfaAppVersionPolicy _setMaintenanceMessageKey(
    ZfaAppVersionPolicy root,
    String value,
  ) => root.copyWith(maintenanceMessageKey: value);
}

/// The reflection-free value descriptor for [ZfaAppVersionPolicy] (arrrrny/zorphy#1167).
final class _ZfaAppVersionPolicyDescriptor
    implements ZorphyValueDescriptor<ZfaAppVersionPolicy> {
  const _ZfaAppVersionPolicyDescriptor._();

  static final List<ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'minimumSupportedVersion',
      (entity) => entity.minimumSupportedVersion,
      (entity, value) =>
          entity.copyWith(minimumSupportedVersion: value as String),
    )),
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'latestVersion',
      (entity) => entity.latestVersion,
      (entity, value) => entity.copyWith(latestVersion: value as String),
    )),
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'storeUrl',
      (entity) => entity.storeUrl,
      (entity, value) => entity.copyWith(storeUrl: value as String),
    )),
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'storeUrlsByCountry',
      (entity) => entity.storeUrlsByCountry,
      (entity, value) =>
          entity.copyWith(storeUrlsByCountry: value as Map<String, String>),
    )),
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'maintenance',
      (entity) => entity.maintenance,
      (entity, value) => entity.copyWith(maintenance: value as bool),
    )),
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'maintenanceCountries',
      (entity) => entity.maintenanceCountries,
      (entity, value) =>
          entity.copyWith(maintenanceCountries: value as List<String>),
    )),
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'softUpgradeMessageKey',
      (entity) => entity.softUpgradeMessageKey,
      (entity, value) =>
          entity.copyWith(softUpgradeMessageKey: value as String),
    )),
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'forceUpgradeMessageKey',
      (entity) => entity.forceUpgradeMessageKey,
      (entity, value) =>
          entity.copyWith(forceUpgradeMessageKey: value as String),
    )),
    (ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
      'maintenanceMessageKey',
      (entity) => entity.maintenanceMessageKey,
      (entity, value) =>
          entity.copyWith(maintenanceMessageKey: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaAppVersionPolicy.minimumSupportedVersionPointer,
    ZfaAppVersionPolicy.latestVersionPointer,
    ZfaAppVersionPolicy.storeUrlPointer,
    ZfaAppVersionPolicy.storeUrlsByCountryPointer,
    ZfaAppVersionPolicy.maintenancePointer,
    ZfaAppVersionPolicy.maintenanceCountriesPointer,
    ZfaAppVersionPolicy.softUpgradeMessageKeyPointer,
    ZfaAppVersionPolicy.forceUpgradeMessageKeyPointer,
    ZfaAppVersionPolicy.maintenanceMessageKeyPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaAppVersionPolicy.minimumSupportedVersionPointer,
    ZfaAppVersionPolicy.latestVersionPointer,
    ZfaAppVersionPolicy.storeUrlPointer,
    ZfaAppVersionPolicy.storeUrlsByCountryPointer,
    ZfaAppVersionPolicy.maintenancePointer,
    ZfaAppVersionPolicy.maintenanceCountriesPointer,
    ZfaAppVersionPolicy.softUpgradeMessageKeyPointer,
    ZfaAppVersionPolicy.forceUpgradeMessageKeyPointer,
    ZfaAppVersionPolicy.maintenanceMessageKeyPointer,
  ];

  String get typeName {
    return 'ZfaAppVersionPolicy';
  }

  List<ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'minimumSupportedVersion',
        (entity) => entity.minimumSupportedVersion,
        (entity, value) =>
            entity.copyWith(minimumSupportedVersion: value as String),
      ),
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'latestVersion',
        (entity) => entity.latestVersion,
        (entity, value) => entity.copyWith(latestVersion: value as String),
      ),
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'storeUrl',
        (entity) => entity.storeUrl,
        (entity, value) => entity.copyWith(storeUrl: value as String),
      ),
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'storeUrlsByCountry',
        (entity) => entity.storeUrlsByCountry,
        (entity, value) =>
            entity.copyWith(storeUrlsByCountry: value as Map<String, String>),
      ),
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'maintenance',
        (entity) => entity.maintenance,
        (entity, value) => entity.copyWith(maintenance: value as bool),
      ),
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'maintenanceCountries',
        (entity) => entity.maintenanceCountries,
        (entity, value) =>
            entity.copyWith(maintenanceCountries: value as List<String>),
      ),
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'softUpgradeMessageKey',
        (entity) => entity.softUpgradeMessageKey,
        (entity, value) =>
            entity.copyWith(softUpgradeMessageKey: value as String),
      ),
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'forceUpgradeMessageKey',
        (entity) => entity.forceUpgradeMessageKey,
        (entity, value) =>
            entity.copyWith(forceUpgradeMessageKey: value as String),
      ),
      ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>(
        'maintenanceMessageKey',
        (entity) => entity.maintenanceMessageKey,
        (entity, value) =>
            entity.copyWith(maintenanceMessageKey: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaAppVersionPolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaAppVersionPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaAppVersionPolicy.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaAppVersionPolicy, Object?>?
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
