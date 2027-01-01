// dart format width=80
part of 'zfa_feature_flag.dart';

// ignore_for_file: type=lint
final class ZfaFeatureFlag
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaFeatureFlag({
    required this.key,
    this.type = ZfaFeatureFlagType.boolean,
    this.boolValue = false,
    this.stringValue = '',
    this.intValue = 0,
    this.killed = false,
    this.rolloutPercentage = 100,
    this.countries = const <String>[],
    this.languages = const <String>[],
    this.minAppVersion = '',
    this.maxAppVersion = '',
  });

  ZfaFeatureFlag.fromTrusted({
    required this.key,
    this.type = ZfaFeatureFlagType.boolean,
    this.boolValue = false,
    this.stringValue = '',
    this.intValue = 0,
    this.killed = false,
    this.rolloutPercentage = 100,
    List<String> countries = const <String>[],
    List<String> languages = const <String>[],
    this.minAppVersion = '',
    this.maxAppVersion = '',
  }) : countries = List<String>.unmodifiable(countries),
       languages = List<String>.unmodifiable(languages);

  final String key;

  final ZfaFeatureFlagType type;

  final bool boolValue;

  final String stringValue;

  final int intValue;

  final bool killed;

  final int rolloutPercentage;

  final List<String> countries;

  final List<String> languages;

  final String minAppVersion;

  final String maxAppVersion;

  static const ZfaFeatureFlagLenses lenses = ZfaFeatureFlagLenses();

  static const ZorphyValueDescriptor<ZfaFeatureFlag> descriptor =
      _ZfaFeatureFlagDescriptor._();

  static const String keyPointer = '/key';

  static const String typePointer = '/type';

  static const String boolValuePointer = '/boolValue';

  static const String stringValuePointer = '/stringValue';

  static const String intValuePointer = '/intValue';

  static const String killedPointer = '/killed';

  static const String rolloutPercentagePointer = '/rolloutPercentage';

  static const String countriesPointer = '/countries';

  static const String languagesPointer = '/languages';

  static const String minAppVersionPointer = '/minAppVersion';

  static const String maxAppVersionPointer = '/maxAppVersion';

  ZfaFeatureFlagCopyWith get copyWith => _ZfaFeatureFlagCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaFeatureFlag &&
        this.key == other.key &&
        this.type == other.type &&
        this.boolValue == other.boolValue &&
        this.stringValue == other.stringValue &&
        this.intValue == other.intValue &&
        this.killed == other.killed &&
        this.rolloutPercentage == other.rolloutPercentage &&
        ZorphyCollections.equals(this.countries, other.countries) &&
        ZorphyCollections.equals(this.languages, other.languages) &&
        this.minAppVersion == other.minAppVersion &&
        this.maxAppVersion == other.maxAppVersion;
  }

  @override
  int get hashCode => Object.hashAll([
    key,
    type,
    boolValue,
    stringValue,
    intValue,
    killed,
    rolloutPercentage,
    ZorphyCollections.hash(countries),
    ZorphyCollections.hash(languages),
    minAppVersion,
    maxAppVersion,
  ]);

  @override
  String toString() =>
      'ZfaFeatureFlag(key: ${key}, type: ${type}, boolValue: ${boolValue}, stringValue: ${stringValue}, intValue: ${intValue}, killed: ${killed}, rolloutPercentage: ${rolloutPercentage}, countries: ${countries}, languages: ${languages}, minAppVersion: ${minAppVersion}, maxAppVersion: ${maxAppVersion})';

  static ZorphyBoundaryResult<ZfaFeatureFlag> fromWire(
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
      return BoundaryErr<ZfaFeatureFlag>(
        targetType: 'ZfaFeatureFlag',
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
          'type',
          'boolValue',
          'stringValue',
          'intValue',
          'killed',
          'rolloutPercentage',
          'countries',
          'languages',
          'minAppVersion',
          'maxAppVersion',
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
    final String? _key = _boundaryAs<String>(raw_key, keyPointer, violations);
    final Object? raw_type = rawMap['type'];
    ZfaFeatureFlagType? _type;
    if (rawMap.containsKey('type')) {
      _type = ZorphyPatchWire.enumByName<ZfaFeatureFlagType>(
        ZfaFeatureFlagType.values,
        raw_type,
        typePointer,
        violations,
      );
    }
    final Object? raw_boolValue = rawMap['boolValue'];
    bool? _boolValue;
    if (rawMap.containsKey('boolValue')) {
      _boolValue = _boundaryAs<bool>(
        raw_boolValue,
        boolValuePointer,
        violations,
      );
    }
    final Object? raw_stringValue = rawMap['stringValue'];
    String? _stringValue;
    if (rawMap.containsKey('stringValue')) {
      _stringValue = _boundaryAs<String>(
        raw_stringValue,
        stringValuePointer,
        violations,
      );
    }
    final Object? raw_intValue = rawMap['intValue'];
    int? _intValue;
    if (rawMap.containsKey('intValue')) {
      _intValue = _boundaryAs<int>(raw_intValue, intValuePointer, violations);
    }
    final Object? raw_killed = rawMap['killed'];
    bool? _killed;
    if (rawMap.containsKey('killed')) {
      _killed = _boundaryAs<bool>(raw_killed, killedPointer, violations);
    }
    final Object? raw_rolloutPercentage = rawMap['rolloutPercentage'];
    int? _rolloutPercentage;
    if (rawMap.containsKey('rolloutPercentage')) {
      _rolloutPercentage = _boundaryAs<int>(
        raw_rolloutPercentage,
        rolloutPercentagePointer,
        violations,
      );
    }
    final Object? raw_countries = rawMap['countries'];
    List<String>? _countries;
    if (rawMap.containsKey('countries')) {
      final list_countries = _boundaryList(
        raw_countries,
        countriesPointer,
        violations,
      );
      if (list_countries != null) {
        final decoded_countries = <String>[];
        for (var i = 0; i < list_countries.length; i++) {
          final path_countries = countriesPointer + '[$i]';
          final element_countries = _boundaryAs<String>(
            list_countries[i],
            path_countries,
            violations,
          );
          if (element_countries != null) {
            decoded_countries.add(element_countries);
          }
        }
        _countries = decoded_countries;
      }
    }
    final Object? raw_languages = rawMap['languages'];
    List<String>? _languages;
    if (rawMap.containsKey('languages')) {
      final list_languages = _boundaryList(
        raw_languages,
        languagesPointer,
        violations,
      );
      if (list_languages != null) {
        final decoded_languages = <String>[];
        for (var i = 0; i < list_languages.length; i++) {
          final path_languages = languagesPointer + '[$i]';
          final element_languages = _boundaryAs<String>(
            list_languages[i],
            path_languages,
            violations,
          );
          if (element_languages != null) {
            decoded_languages.add(element_languages);
          }
        }
        _languages = decoded_languages;
      }
    }
    final Object? raw_minAppVersion = rawMap['minAppVersion'];
    String? _minAppVersion;
    if (rawMap.containsKey('minAppVersion')) {
      _minAppVersion = _boundaryAs<String>(
        raw_minAppVersion,
        minAppVersionPointer,
        violations,
      );
    }
    final Object? raw_maxAppVersion = rawMap['maxAppVersion'];
    String? _maxAppVersion;
    if (rawMap.containsKey('maxAppVersion')) {
      _maxAppVersion = _boundaryAs<String>(
        raw_maxAppVersion,
        maxAppVersionPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaFeatureFlag>(
        targetType: 'ZfaFeatureFlag',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaFeatureFlag>(
      ZfaFeatureFlag.fromTrusted(
        key: _key!,
        type: rawMap.containsKey('type') ? _type! : _zorphyDefault_type(),
        boolValue: rawMap.containsKey('boolValue')
            ? _boolValue!
            : _zorphyDefault_boolValue(),
        stringValue: rawMap.containsKey('stringValue')
            ? _stringValue!
            : _zorphyDefault_stringValue(),
        intValue: rawMap.containsKey('intValue')
            ? _intValue!
            : _zorphyDefault_intValue(),
        killed: rawMap.containsKey('killed')
            ? _killed!
            : _zorphyDefault_killed(),
        rolloutPercentage: rawMap.containsKey('rolloutPercentage')
            ? _rolloutPercentage!
            : _zorphyDefault_rolloutPercentage(),
        countries: rawMap.containsKey('countries')
            ? _countries!
            : _zorphyDefault_countries(),
        languages: rawMap.containsKey('languages')
            ? _languages!
            : _zorphyDefault_languages(),
        minAppVersion: rawMap.containsKey('minAppVersion')
            ? _minAppVersion!
            : _zorphyDefault_minAppVersion(),
        maxAppVersion: rawMap.containsKey('maxAppVersion')
            ? _maxAppVersion!
            : _zorphyDefault_maxAppVersion(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaFeatureFlag',
      );
    }
    final map = <String, Object?>{};
    map['key'] = this.key;
    map['type'] = EnumName(this.type).name;
    map['boolValue'] = this.boolValue;
    map['stringValue'] = this.stringValue;
    map['intValue'] = this.intValue;
    map['killed'] = this.killed;
    map['rolloutPercentage'] = this.rolloutPercentage;
    map['countries'] = this.countries;
    map['languages'] = this.languages;
    map['minAppVersion'] = this.minAppVersion;
    map['maxAppVersion'] = this.maxAppVersion;
    return map;
  }

  static ZfaFeatureFlagType _zorphyDefault_type() {
    return ZfaFeatureFlagType.boolean;
  }

  static bool _zorphyDefault_boolValue() {
    return false;
  }

  static String _zorphyDefault_stringValue() {
    return '';
  }

  static int _zorphyDefault_intValue() {
    return 0;
  }

  static bool _zorphyDefault_killed() {
    return false;
  }

  static int _zorphyDefault_rolloutPercentage() {
    return 100;
  }

  static List<String> _zorphyDefault_countries() {
    return const <String>[];
  }

  static List<String> _zorphyDefault_languages() {
    return const <String>[];
  }

  static String _zorphyDefault_minAppVersion() {
    return '';
  }

  static String _zorphyDefault_maxAppVersion() {
    return '';
  }

  static ZorphyBoundaryResult<ZfaFeatureFlag> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaFeatureFlag.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaFeatureFlag].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaFeatureFlag, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      keyPointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: keyPointer,
        get: (root) => root.key,
        set: (root, value) => root.copyWith(key: value as String),
      ),
      typePointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: typePointer,
        get: (root) => root.type,
        set: (root, value) => root.copyWith(type: value as ZfaFeatureFlagType),
      ),
      boolValuePointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: boolValuePointer,
        get: (root) => root.boolValue,
        set: (root, value) => root.copyWith(boolValue: value as bool),
      ),
      stringValuePointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: stringValuePointer,
        get: (root) => root.stringValue,
        set: (root, value) => root.copyWith(stringValue: value as String),
      ),
      intValuePointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: intValuePointer,
        get: (root) => root.intValue,
        set: (root, value) => root.copyWith(intValue: value as int),
      ),
      killedPointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: killedPointer,
        get: (root) => root.killed,
        set: (root, value) => root.copyWith(killed: value as bool),
      ),
      rolloutPercentagePointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: rolloutPercentagePointer,
        get: (root) => root.rolloutPercentage,
        set: (root, value) => root.copyWith(rolloutPercentage: value as int),
      ),
      countriesPointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: countriesPointer,
        get: (root) => root.countries,
        set: (root, value) => root.copyWith(countries: value as List<String>),
      ),
      languagesPointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: languagesPointer,
        get: (root) => root.languages,
        set: (root, value) => root.copyWith(languages: value as List<String>),
      ),
      minAppVersionPointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: minAppVersionPointer,
        get: (root) => root.minAppVersion,
        set: (root, value) => root.copyWith(minAppVersion: value as String),
      ),
      maxAppVersionPointer => ZorphyLens<ZfaFeatureFlag, Object?>(
        path: maxAppVersionPointer,
        get: (root) => root.maxAppVersion,
        set: (root, value) => root.copyWith(maxAppVersion: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaFeatureFlagCopyWith {
  ZfaFeatureFlag call({
    String? key,
    ZfaFeatureFlagType? type,
    bool? boolValue,
    String? stringValue,
    int? intValue,
    bool? killed,
    int? rolloutPercentage,
    List<String>? countries,
    List<String>? languages,
    String? minAppVersion,
    String? maxAppVersion,
  });
}

final class _ZfaFeatureFlagCopyWith implements ZfaFeatureFlagCopyWith {
  const _ZfaFeatureFlagCopyWith(this._value);

  final ZfaFeatureFlag _value;

  @override
  ZfaFeatureFlag call({
    Object? key,
    Object? type,
    Object? boolValue,
    Object? stringValue,
    Object? intValue,
    Object? killed,
    Object? rolloutPercentage,
    Object? countries,
    Object? languages,
    Object? minAppVersion,
    Object? maxAppVersion,
  }) {
    _value;
    return ZfaFeatureFlag.fromTrusted(
      key: key == null ? _value.key : key as String,
      type: type == null ? _value.type : type as ZfaFeatureFlagType,
      boolValue: boolValue == null ? _value.boolValue : boolValue as bool,
      stringValue: stringValue == null
          ? _value.stringValue
          : stringValue as String,
      intValue: intValue == null ? _value.intValue : intValue as int,
      killed: killed == null ? _value.killed : killed as bool,
      rolloutPercentage: rolloutPercentage == null
          ? _value.rolloutPercentage
          : rolloutPercentage as int,
      countries: countries == null
          ? _value.countries
          : countries as List<String>,
      languages: languages == null
          ? _value.languages
          : languages as List<String>,
      minAppVersion: minAppVersion == null
          ? _value.minAppVersion
          : minAppVersion as String,
      maxAppVersion: maxAppVersion == null
          ? _value.maxAppVersion
          : maxAppVersion as String,
    );
  }
}

class ZfaFeatureFlagMockData {
  ZfaFeatureFlagMockData._();

  static ZfaFeatureFlag single({int seed = 0, int depth = 0}) {
    return ZfaFeatureFlag.fromTrusted(
      key: 'key-${seed}',
      type: ZfaFeatureFlagType.values[seed % ZfaFeatureFlagType.values.length],
      boolValue: (seed + 487) % 2 == 0,
      stringValue: 'stringvalue-${seed}',
      intValue: seed % 97 + 130,
      killed: (seed + 309) % 2 == 0,
      rolloutPercentage: seed % 97 + 627,
      countries: ['countries-${seed}'],
      languages: ['languages-${seed}'],
      minAppVersion: 'minappversion-${seed}',
      maxAppVersion: 'maxappversion-${seed}',
    );
  }

  static ZfaFeatureFlag? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaFeatureFlag> list({int count = 10}) {
    return List<ZfaFeatureFlag>.generate(count, (index) => single(seed: index));
  }
}

class ZfaFeatureFlagWireFixtures {
  ZfaFeatureFlagWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaFeatureFlagMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('key'));
    maps.add(Map<String, Object?>.of(base)..['key'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['boolValue'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..['stringValue'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['intValue'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..['killed'] = 'not-a-bool');
    maps.add(
      Map<String, Object?>.of(base)..['rolloutPercentage'] = 'not-an-int',
    );
    maps.add(Map<String, Object?>.of(base)..['countries'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..['languages'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..['minAppVersion'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['maxAppVersion'] = 12345);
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

/// Typed lenses over [ZfaFeatureFlag] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaFeatureFlag.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaFeatureFlagLenses {
  const ZfaFeatureFlagLenses();

  ZorphyLens<ZfaFeatureFlag, String> get key =>
      const ZorphyLens<ZfaFeatureFlag, String>(
        path: ZfaFeatureFlag.keyPointer,
        get: _getKey,
        set: _setKey,
      );

  static String _getKey(ZfaFeatureFlag root) => root.key;

  static ZfaFeatureFlag _setKey(ZfaFeatureFlag root, String value) =>
      root.copyWith(key: value);

  ZorphyLens<ZfaFeatureFlag, ZfaFeatureFlagType> get type =>
      const ZorphyLens<ZfaFeatureFlag, ZfaFeatureFlagType>(
        path: ZfaFeatureFlag.typePointer,
        get: _getType,
        set: _setType,
      );

  static ZfaFeatureFlagType _getType(ZfaFeatureFlag root) => root.type;

  static ZfaFeatureFlag _setType(
    ZfaFeatureFlag root,
    ZfaFeatureFlagType value,
  ) => root.copyWith(type: value);

  ZorphyLens<ZfaFeatureFlag, bool> get boolValue =>
      const ZorphyLens<ZfaFeatureFlag, bool>(
        path: ZfaFeatureFlag.boolValuePointer,
        get: _getBoolValue,
        set: _setBoolValue,
      );

  static bool _getBoolValue(ZfaFeatureFlag root) => root.boolValue;

  static ZfaFeatureFlag _setBoolValue(ZfaFeatureFlag root, bool value) =>
      root.copyWith(boolValue: value);

  ZorphyLens<ZfaFeatureFlag, String> get stringValue =>
      const ZorphyLens<ZfaFeatureFlag, String>(
        path: ZfaFeatureFlag.stringValuePointer,
        get: _getStringValue,
        set: _setStringValue,
      );

  static String _getStringValue(ZfaFeatureFlag root) => root.stringValue;

  static ZfaFeatureFlag _setStringValue(ZfaFeatureFlag root, String value) =>
      root.copyWith(stringValue: value);

  ZorphyLens<ZfaFeatureFlag, int> get intValue =>
      const ZorphyLens<ZfaFeatureFlag, int>(
        path: ZfaFeatureFlag.intValuePointer,
        get: _getIntValue,
        set: _setIntValue,
      );

  static int _getIntValue(ZfaFeatureFlag root) => root.intValue;

  static ZfaFeatureFlag _setIntValue(ZfaFeatureFlag root, int value) =>
      root.copyWith(intValue: value);

  ZorphyLens<ZfaFeatureFlag, bool> get killed =>
      const ZorphyLens<ZfaFeatureFlag, bool>(
        path: ZfaFeatureFlag.killedPointer,
        get: _getKilled,
        set: _setKilled,
      );

  static bool _getKilled(ZfaFeatureFlag root) => root.killed;

  static ZfaFeatureFlag _setKilled(ZfaFeatureFlag root, bool value) =>
      root.copyWith(killed: value);

  ZorphyLens<ZfaFeatureFlag, int> get rolloutPercentage =>
      const ZorphyLens<ZfaFeatureFlag, int>(
        path: ZfaFeatureFlag.rolloutPercentagePointer,
        get: _getRolloutPercentage,
        set: _setRolloutPercentage,
      );

  static int _getRolloutPercentage(ZfaFeatureFlag root) =>
      root.rolloutPercentage;

  static ZfaFeatureFlag _setRolloutPercentage(ZfaFeatureFlag root, int value) =>
      root.copyWith(rolloutPercentage: value);

  ZorphyLens<ZfaFeatureFlag, List<String>> get countries =>
      const ZorphyLens<ZfaFeatureFlag, List<String>>(
        path: ZfaFeatureFlag.countriesPointer,
        get: _getCountries,
        set: _setCountries,
      );

  static List<String> _getCountries(ZfaFeatureFlag root) => root.countries;

  static ZfaFeatureFlag _setCountries(
    ZfaFeatureFlag root,
    List<String> value,
  ) => root.copyWith(countries: value);

  ZorphyLens<ZfaFeatureFlag, List<String>> get languages =>
      const ZorphyLens<ZfaFeatureFlag, List<String>>(
        path: ZfaFeatureFlag.languagesPointer,
        get: _getLanguages,
        set: _setLanguages,
      );

  static List<String> _getLanguages(ZfaFeatureFlag root) => root.languages;

  static ZfaFeatureFlag _setLanguages(
    ZfaFeatureFlag root,
    List<String> value,
  ) => root.copyWith(languages: value);

  ZorphyLens<ZfaFeatureFlag, String> get minAppVersion =>
      const ZorphyLens<ZfaFeatureFlag, String>(
        path: ZfaFeatureFlag.minAppVersionPointer,
        get: _getMinAppVersion,
        set: _setMinAppVersion,
      );

  static String _getMinAppVersion(ZfaFeatureFlag root) => root.minAppVersion;

  static ZfaFeatureFlag _setMinAppVersion(ZfaFeatureFlag root, String value) =>
      root.copyWith(minAppVersion: value);

  ZorphyLens<ZfaFeatureFlag, String> get maxAppVersion =>
      const ZorphyLens<ZfaFeatureFlag, String>(
        path: ZfaFeatureFlag.maxAppVersionPointer,
        get: _getMaxAppVersion,
        set: _setMaxAppVersion,
      );

  static String _getMaxAppVersion(ZfaFeatureFlag root) => root.maxAppVersion;

  static ZfaFeatureFlag _setMaxAppVersion(ZfaFeatureFlag root, String value) =>
      root.copyWith(maxAppVersion: value);
}

/// Typed field descriptors over [ZfaFeatureFlag] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaFeatureFlagFields.all`.
abstract final class ZfaFeatureFlagFields {
  static const ZorphyField<ZfaFeatureFlag, String> key =
      ZorphyField<ZfaFeatureFlag, String>(
        name: 'key',
        jsonKey: 'key',
        pointer: ZfaFeatureFlag.keyPointer,
        get: _getKey,
        set: _setKey,
      );

  static const ZorphyField<ZfaFeatureFlag, ZfaFeatureFlagType> type =
      ZorphyField<ZfaFeatureFlag, ZfaFeatureFlagType>(
        name: 'type',
        jsonKey: 'type',
        pointer: ZfaFeatureFlag.typePointer,
        get: _getType,
        set: _setType,
      );

  static const ZorphyField<ZfaFeatureFlag, bool> boolValue =
      ZorphyField<ZfaFeatureFlag, bool>(
        name: 'boolValue',
        jsonKey: 'boolValue',
        pointer: ZfaFeatureFlag.boolValuePointer,
        get: _getBoolValue,
        set: _setBoolValue,
      );

  static const ZorphyField<ZfaFeatureFlag, String> stringValue =
      ZorphyField<ZfaFeatureFlag, String>(
        name: 'stringValue',
        jsonKey: 'stringValue',
        pointer: ZfaFeatureFlag.stringValuePointer,
        get: _getStringValue,
        set: _setStringValue,
      );

  static const ZorphyField<ZfaFeatureFlag, int> intValue =
      ZorphyField<ZfaFeatureFlag, int>(
        name: 'intValue',
        jsonKey: 'intValue',
        pointer: ZfaFeatureFlag.intValuePointer,
        get: _getIntValue,
        set: _setIntValue,
      );

  static const ZorphyField<ZfaFeatureFlag, bool> killed =
      ZorphyField<ZfaFeatureFlag, bool>(
        name: 'killed',
        jsonKey: 'killed',
        pointer: ZfaFeatureFlag.killedPointer,
        get: _getKilled,
        set: _setKilled,
      );

  static const ZorphyField<ZfaFeatureFlag, int> rolloutPercentage =
      ZorphyField<ZfaFeatureFlag, int>(
        name: 'rolloutPercentage',
        jsonKey: 'rolloutPercentage',
        pointer: ZfaFeatureFlag.rolloutPercentagePointer,
        get: _getRolloutPercentage,
        set: _setRolloutPercentage,
      );

  static const ZorphyField<ZfaFeatureFlag, List<String>> countries =
      ZorphyField<ZfaFeatureFlag, List<String>>(
        name: 'countries',
        jsonKey: 'countries',
        pointer: ZfaFeatureFlag.countriesPointer,
        get: _getCountries,
        set: _setCountries,
      );

  static const ZorphyField<ZfaFeatureFlag, List<String>> languages =
      ZorphyField<ZfaFeatureFlag, List<String>>(
        name: 'languages',
        jsonKey: 'languages',
        pointer: ZfaFeatureFlag.languagesPointer,
        get: _getLanguages,
        set: _setLanguages,
      );

  static const ZorphyField<ZfaFeatureFlag, String> minAppVersion =
      ZorphyField<ZfaFeatureFlag, String>(
        name: 'minAppVersion',
        jsonKey: 'minAppVersion',
        pointer: ZfaFeatureFlag.minAppVersionPointer,
        get: _getMinAppVersion,
        set: _setMinAppVersion,
      );

  static const ZorphyField<ZfaFeatureFlag, String> maxAppVersion =
      ZorphyField<ZfaFeatureFlag, String>(
        name: 'maxAppVersion',
        jsonKey: 'maxAppVersion',
        pointer: ZfaFeatureFlag.maxAppVersionPointer,
        get: _getMaxAppVersion,
        set: _setMaxAppVersion,
      );

  static final List<ZorphyField<ZfaFeatureFlag, Object?>> all =
      List.unmodifiable([
        key.asObject,
        type.asObject,
        boolValue.asObject,
        stringValue.asObject,
        intValue.asObject,
        killed.asObject,
        rolloutPercentage.asObject,
        countries.asObject,
        languages.asObject,
        minAppVersion.asObject,
        maxAppVersion.asObject,
      ]);

  static String _getKey(ZfaFeatureFlag root) => root.key;

  static ZfaFeatureFlag _setKey(ZfaFeatureFlag root, String value) =>
      root.copyWith(key: value);

  static ZfaFeatureFlagType _getType(ZfaFeatureFlag root) => root.type;

  static ZfaFeatureFlag _setType(
    ZfaFeatureFlag root,
    ZfaFeatureFlagType value,
  ) => root.copyWith(type: value);

  static bool _getBoolValue(ZfaFeatureFlag root) => root.boolValue;

  static ZfaFeatureFlag _setBoolValue(ZfaFeatureFlag root, bool value) =>
      root.copyWith(boolValue: value);

  static String _getStringValue(ZfaFeatureFlag root) => root.stringValue;

  static ZfaFeatureFlag _setStringValue(ZfaFeatureFlag root, String value) =>
      root.copyWith(stringValue: value);

  static int _getIntValue(ZfaFeatureFlag root) => root.intValue;

  static ZfaFeatureFlag _setIntValue(ZfaFeatureFlag root, int value) =>
      root.copyWith(intValue: value);

  static bool _getKilled(ZfaFeatureFlag root) => root.killed;

  static ZfaFeatureFlag _setKilled(ZfaFeatureFlag root, bool value) =>
      root.copyWith(killed: value);

  static int _getRolloutPercentage(ZfaFeatureFlag root) =>
      root.rolloutPercentage;

  static ZfaFeatureFlag _setRolloutPercentage(ZfaFeatureFlag root, int value) =>
      root.copyWith(rolloutPercentage: value);

  static List<String> _getCountries(ZfaFeatureFlag root) => root.countries;

  static ZfaFeatureFlag _setCountries(
    ZfaFeatureFlag root,
    List<String> value,
  ) => root.copyWith(countries: value);

  static List<String> _getLanguages(ZfaFeatureFlag root) => root.languages;

  static ZfaFeatureFlag _setLanguages(
    ZfaFeatureFlag root,
    List<String> value,
  ) => root.copyWith(languages: value);

  static String _getMinAppVersion(ZfaFeatureFlag root) => root.minAppVersion;

  static ZfaFeatureFlag _setMinAppVersion(ZfaFeatureFlag root, String value) =>
      root.copyWith(minAppVersion: value);

  static String _getMaxAppVersion(ZfaFeatureFlag root) => root.maxAppVersion;

  static ZfaFeatureFlag _setMaxAppVersion(ZfaFeatureFlag root, String value) =>
      root.copyWith(maxAppVersion: value);
}

/// The reflection-free value descriptor for [ZfaFeatureFlag] (arrrrny/zorphy#1167).
final class _ZfaFeatureFlagDescriptor
    implements ZorphyValueDescriptor<ZfaFeatureFlag> {
  const _ZfaFeatureFlagDescriptor._();

  static final List<ZorphyDescriptorField<ZfaFeatureFlag, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'key',
      (entity) => entity.key,
      (entity, value) => entity.copyWith(key: value as String),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'type',
      (entity) => entity.type,
      (entity, value) => entity.copyWith(type: value as ZfaFeatureFlagType),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'boolValue',
      (entity) => entity.boolValue,
      (entity, value) => entity.copyWith(boolValue: value as bool),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'stringValue',
      (entity) => entity.stringValue,
      (entity, value) => entity.copyWith(stringValue: value as String),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'intValue',
      (entity) => entity.intValue,
      (entity, value) => entity.copyWith(intValue: value as int),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'killed',
      (entity) => entity.killed,
      (entity, value) => entity.copyWith(killed: value as bool),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'rolloutPercentage',
      (entity) => entity.rolloutPercentage,
      (entity, value) => entity.copyWith(rolloutPercentage: value as int),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'countries',
      (entity) => entity.countries,
      (entity, value) => entity.copyWith(countries: value as List<String>),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'languages',
      (entity) => entity.languages,
      (entity, value) => entity.copyWith(languages: value as List<String>),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'minAppVersion',
      (entity) => entity.minAppVersion,
      (entity, value) => entity.copyWith(minAppVersion: value as String),
    )),
    (ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
      'maxAppVersion',
      (entity) => entity.maxAppVersion,
      (entity, value) => entity.copyWith(maxAppVersion: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaFeatureFlag.keyPointer,
    ZfaFeatureFlag.typePointer,
    ZfaFeatureFlag.boolValuePointer,
    ZfaFeatureFlag.stringValuePointer,
    ZfaFeatureFlag.intValuePointer,
    ZfaFeatureFlag.killedPointer,
    ZfaFeatureFlag.rolloutPercentagePointer,
    ZfaFeatureFlag.countriesPointer,
    ZfaFeatureFlag.languagesPointer,
    ZfaFeatureFlag.minAppVersionPointer,
    ZfaFeatureFlag.maxAppVersionPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaFeatureFlag.keyPointer,
    ZfaFeatureFlag.typePointer,
    ZfaFeatureFlag.boolValuePointer,
    ZfaFeatureFlag.stringValuePointer,
    ZfaFeatureFlag.intValuePointer,
    ZfaFeatureFlag.killedPointer,
    ZfaFeatureFlag.rolloutPercentagePointer,
    ZfaFeatureFlag.countriesPointer,
    ZfaFeatureFlag.languagesPointer,
    ZfaFeatureFlag.minAppVersionPointer,
    ZfaFeatureFlag.maxAppVersionPointer,
  ];

  String get typeName {
    return 'ZfaFeatureFlag';
  }

  List<ZorphyDescriptorField<ZfaFeatureFlag, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'key',
        (entity) => entity.key,
        (entity, value) => entity.copyWith(key: value as String),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'type',
        (entity) => entity.type,
        (entity, value) => entity.copyWith(type: value as ZfaFeatureFlagType),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'boolValue',
        (entity) => entity.boolValue,
        (entity, value) => entity.copyWith(boolValue: value as bool),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'stringValue',
        (entity) => entity.stringValue,
        (entity, value) => entity.copyWith(stringValue: value as String),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'intValue',
        (entity) => entity.intValue,
        (entity, value) => entity.copyWith(intValue: value as int),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'killed',
        (entity) => entity.killed,
        (entity, value) => entity.copyWith(killed: value as bool),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'rolloutPercentage',
        (entity) => entity.rolloutPercentage,
        (entity, value) => entity.copyWith(rolloutPercentage: value as int),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'countries',
        (entity) => entity.countries,
        (entity, value) => entity.copyWith(countries: value as List<String>),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'languages',
        (entity) => entity.languages,
        (entity, value) => entity.copyWith(languages: value as List<String>),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'minAppVersion',
        (entity) => entity.minAppVersion,
        (entity, value) => entity.copyWith(minAppVersion: value as String),
      ),
      ZorphyDescriptorField<ZfaFeatureFlag, Object?>(
        'maxAppVersion',
        (entity) => entity.maxAppVersion,
        (entity, value) => entity.copyWith(maxAppVersion: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaFeatureFlag entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaFeatureFlag> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaFeatureFlag.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaFeatureFlag, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaFeatureFlag, Object?>? _descriptorByPointer(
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
