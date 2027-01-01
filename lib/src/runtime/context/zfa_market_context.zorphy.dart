// dart format width=80
part of 'zfa_market_context.dart';

// ignore_for_file: type=lint
final class ZfaMarketContext
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaMarketContext({
    required this.languageTag,
    required this.countryCode,
    required this.currencyCode,
    required this.timeZoneId,
    required this.isRtl,
  });

  const ZfaMarketContext.fromTrusted({
    required this.languageTag,
    required this.countryCode,
    required this.currencyCode,
    required this.timeZoneId,
    required this.isRtl,
  });

  final String languageTag;

  final String countryCode;

  final String currencyCode;

  final String timeZoneId;

  final bool isRtl;

  static const ZfaMarketContextLenses lenses = ZfaMarketContextLenses();

  static const ZorphyValueDescriptor<ZfaMarketContext> descriptor =
      _ZfaMarketContextDescriptor._();

  static const String languageTagPointer = '/languageTag';

  static const String countryCodePointer = '/countryCode';

  static const String currencyCodePointer = '/currencyCode';

  static const String timeZoneIdPointer = '/timeZoneId';

  static const String isRtlPointer = '/isRtl';

  ZfaMarketContextCopyWith get copyWith => _ZfaMarketContextCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaMarketContext &&
        this.languageTag == other.languageTag &&
        this.countryCode == other.countryCode &&
        this.currencyCode == other.currencyCode &&
        this.timeZoneId == other.timeZoneId &&
        this.isRtl == other.isRtl;
  }

  @override
  int get hashCode => Object.hashAll([
    languageTag,
    countryCode,
    currencyCode,
    timeZoneId,
    isRtl,
  ]);

  @override
  String toString() =>
      'ZfaMarketContext(languageTag: ${languageTag}, countryCode: ${countryCode}, currencyCode: ${currencyCode}, timeZoneId: ${timeZoneId}, isRtl: ${isRtl})';

  static ZorphyBoundaryResult<ZfaMarketContext> fromWire(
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
      return BoundaryErr<ZfaMarketContext>(
        targetType: 'ZfaMarketContext',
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
          'languageTag',
          'countryCode',
          'currencyCode',
          'timeZoneId',
          'isRtl',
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
    final Object? raw_languageTag = rawMap['languageTag'];
    final String? _languageTag = _boundaryAs<String>(
      raw_languageTag,
      languageTagPointer,
      violations,
    );
    final Object? raw_countryCode = rawMap['countryCode'];
    final String? _countryCode = _boundaryAs<String>(
      raw_countryCode,
      countryCodePointer,
      violations,
    );
    final Object? raw_currencyCode = rawMap['currencyCode'];
    final String? _currencyCode = _boundaryAs<String>(
      raw_currencyCode,
      currencyCodePointer,
      violations,
    );
    final Object? raw_timeZoneId = rawMap['timeZoneId'];
    final String? _timeZoneId = _boundaryAs<String>(
      raw_timeZoneId,
      timeZoneIdPointer,
      violations,
    );
    final Object? raw_isRtl = rawMap['isRtl'];
    final bool? _isRtl = _boundaryAs<bool>(raw_isRtl, isRtlPointer, violations);
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaMarketContext>(
        targetType: 'ZfaMarketContext',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaMarketContext>(
      ZfaMarketContext.fromTrusted(
        languageTag: _languageTag!,
        countryCode: _countryCode!,
        currencyCode: _currencyCode!,
        timeZoneId: _timeZoneId!,
        isRtl: _isRtl!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaMarketContext',
      );
    }
    final map = <String, Object?>{};
    map['languageTag'] = this.languageTag;
    map['countryCode'] = this.countryCode;
    map['currencyCode'] = this.currencyCode;
    map['timeZoneId'] = this.timeZoneId;
    map['isRtl'] = this.isRtl;
    return map;
  }

  static ZorphyBoundaryResult<ZfaMarketContext> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaMarketContext.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaMarketContext].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaMarketContext, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      languageTagPointer => ZorphyLens<ZfaMarketContext, Object?>(
        path: languageTagPointer,
        get: (root) => root.languageTag,
        set: (root, value) => root.copyWith(languageTag: value as String),
      ),
      countryCodePointer => ZorphyLens<ZfaMarketContext, Object?>(
        path: countryCodePointer,
        get: (root) => root.countryCode,
        set: (root, value) => root.copyWith(countryCode: value as String),
      ),
      currencyCodePointer => ZorphyLens<ZfaMarketContext, Object?>(
        path: currencyCodePointer,
        get: (root) => root.currencyCode,
        set: (root, value) => root.copyWith(currencyCode: value as String),
      ),
      timeZoneIdPointer => ZorphyLens<ZfaMarketContext, Object?>(
        path: timeZoneIdPointer,
        get: (root) => root.timeZoneId,
        set: (root, value) => root.copyWith(timeZoneId: value as String),
      ),
      isRtlPointer => ZorphyLens<ZfaMarketContext, Object?>(
        path: isRtlPointer,
        get: (root) => root.isRtl,
        set: (root, value) => root.copyWith(isRtl: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaMarketContextCopyWith {
  ZfaMarketContext call({
    String? languageTag,
    String? countryCode,
    String? currencyCode,
    String? timeZoneId,
    bool? isRtl,
  });
}

final class _ZfaMarketContextCopyWith implements ZfaMarketContextCopyWith {
  const _ZfaMarketContextCopyWith(this._value);

  final ZfaMarketContext _value;

  @override
  ZfaMarketContext call({
    Object? languageTag,
    Object? countryCode,
    Object? currencyCode,
    Object? timeZoneId,
    Object? isRtl,
  }) {
    _value;
    return ZfaMarketContext.fromTrusted(
      languageTag: languageTag == null
          ? _value.languageTag
          : languageTag as String,
      countryCode: countryCode == null
          ? _value.countryCode
          : countryCode as String,
      currencyCode: currencyCode == null
          ? _value.currencyCode
          : currencyCode as String,
      timeZoneId: timeZoneId == null ? _value.timeZoneId : timeZoneId as String,
      isRtl: isRtl == null ? _value.isRtl : isRtl as bool,
    );
  }
}

class ZfaMarketContextMockData {
  ZfaMarketContextMockData._();

  static ZfaMarketContext single({int seed = 0, int depth = 0}) {
    return ZfaMarketContext.fromTrusted(
      languageTag: 'languagetag-${seed}',
      countryCode: 'countrycode-${seed}',
      currencyCode: 'currencycode-${seed}',
      timeZoneId: 'timezoneid-${seed}',
      isRtl: seed.isEven,
    );
  }

  static ZfaMarketContext? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaMarketContext> list({int count = 10}) {
    return List<ZfaMarketContext>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaMarketContextWireFixtures {
  ZfaMarketContextWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaMarketContextMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('languageTag'));
    maps.add(Map<String, Object?>.of(base)..['languageTag'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('countryCode'));
    maps.add(Map<String, Object?>.of(base)..['countryCode'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('currencyCode'));
    maps.add(Map<String, Object?>.of(base)..['currencyCode'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('timeZoneId'));
    maps.add(Map<String, Object?>.of(base)..['timeZoneId'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('isRtl'));
    maps.add(Map<String, Object?>.of(base)..['isRtl'] = 'not-a-bool');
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

/// Typed lenses over [ZfaMarketContext] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaMarketContext.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaMarketContextLenses {
  const ZfaMarketContextLenses();

  ZorphyLens<ZfaMarketContext, String> get languageTag =>
      const ZorphyLens<ZfaMarketContext, String>(
        path: ZfaMarketContext.languageTagPointer,
        get: _getLanguageTag,
        set: _setLanguageTag,
      );

  static String _getLanguageTag(ZfaMarketContext root) => root.languageTag;

  static ZfaMarketContext _setLanguageTag(
    ZfaMarketContext root,
    String value,
  ) => root.copyWith(languageTag: value);

  ZorphyLens<ZfaMarketContext, String> get countryCode =>
      const ZorphyLens<ZfaMarketContext, String>(
        path: ZfaMarketContext.countryCodePointer,
        get: _getCountryCode,
        set: _setCountryCode,
      );

  static String _getCountryCode(ZfaMarketContext root) => root.countryCode;

  static ZfaMarketContext _setCountryCode(
    ZfaMarketContext root,
    String value,
  ) => root.copyWith(countryCode: value);

  ZorphyLens<ZfaMarketContext, String> get currencyCode =>
      const ZorphyLens<ZfaMarketContext, String>(
        path: ZfaMarketContext.currencyCodePointer,
        get: _getCurrencyCode,
        set: _setCurrencyCode,
      );

  static String _getCurrencyCode(ZfaMarketContext root) => root.currencyCode;

  static ZfaMarketContext _setCurrencyCode(
    ZfaMarketContext root,
    String value,
  ) => root.copyWith(currencyCode: value);

  ZorphyLens<ZfaMarketContext, String> get timeZoneId =>
      const ZorphyLens<ZfaMarketContext, String>(
        path: ZfaMarketContext.timeZoneIdPointer,
        get: _getTimeZoneId,
        set: _setTimeZoneId,
      );

  static String _getTimeZoneId(ZfaMarketContext root) => root.timeZoneId;

  static ZfaMarketContext _setTimeZoneId(ZfaMarketContext root, String value) =>
      root.copyWith(timeZoneId: value);

  ZorphyLens<ZfaMarketContext, bool> get isRtl =>
      const ZorphyLens<ZfaMarketContext, bool>(
        path: ZfaMarketContext.isRtlPointer,
        get: _getIsRtl,
        set: _setIsRtl,
      );

  static bool _getIsRtl(ZfaMarketContext root) => root.isRtl;

  static ZfaMarketContext _setIsRtl(ZfaMarketContext root, bool value) =>
      root.copyWith(isRtl: value);
}

/// Typed field descriptors over [ZfaMarketContext] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaMarketContextFields.all`.
abstract final class ZfaMarketContextFields {
  static const ZorphyField<ZfaMarketContext, String> languageTag =
      ZorphyField<ZfaMarketContext, String>(
        name: 'languageTag',
        jsonKey: 'languageTag',
        pointer: ZfaMarketContext.languageTagPointer,
        get: _getLanguageTag,
        set: _setLanguageTag,
      );

  static const ZorphyField<ZfaMarketContext, String> countryCode =
      ZorphyField<ZfaMarketContext, String>(
        name: 'countryCode',
        jsonKey: 'countryCode',
        pointer: ZfaMarketContext.countryCodePointer,
        get: _getCountryCode,
        set: _setCountryCode,
      );

  static const ZorphyField<ZfaMarketContext, String> currencyCode =
      ZorphyField<ZfaMarketContext, String>(
        name: 'currencyCode',
        jsonKey: 'currencyCode',
        pointer: ZfaMarketContext.currencyCodePointer,
        get: _getCurrencyCode,
        set: _setCurrencyCode,
      );

  static const ZorphyField<ZfaMarketContext, String> timeZoneId =
      ZorphyField<ZfaMarketContext, String>(
        name: 'timeZoneId',
        jsonKey: 'timeZoneId',
        pointer: ZfaMarketContext.timeZoneIdPointer,
        get: _getTimeZoneId,
        set: _setTimeZoneId,
      );

  static const ZorphyField<ZfaMarketContext, bool> isRtl =
      ZorphyField<ZfaMarketContext, bool>(
        name: 'isRtl',
        jsonKey: 'isRtl',
        pointer: ZfaMarketContext.isRtlPointer,
        get: _getIsRtl,
        set: _setIsRtl,
      );

  static final List<ZorphyField<ZfaMarketContext, Object?>> all =
      List.unmodifiable([
        languageTag.asObject,
        countryCode.asObject,
        currencyCode.asObject,
        timeZoneId.asObject,
        isRtl.asObject,
      ]);

  static String _getLanguageTag(ZfaMarketContext root) => root.languageTag;

  static ZfaMarketContext _setLanguageTag(
    ZfaMarketContext root,
    String value,
  ) => root.copyWith(languageTag: value);

  static String _getCountryCode(ZfaMarketContext root) => root.countryCode;

  static ZfaMarketContext _setCountryCode(
    ZfaMarketContext root,
    String value,
  ) => root.copyWith(countryCode: value);

  static String _getCurrencyCode(ZfaMarketContext root) => root.currencyCode;

  static ZfaMarketContext _setCurrencyCode(
    ZfaMarketContext root,
    String value,
  ) => root.copyWith(currencyCode: value);

  static String _getTimeZoneId(ZfaMarketContext root) => root.timeZoneId;

  static ZfaMarketContext _setTimeZoneId(ZfaMarketContext root, String value) =>
      root.copyWith(timeZoneId: value);

  static bool _getIsRtl(ZfaMarketContext root) => root.isRtl;

  static ZfaMarketContext _setIsRtl(ZfaMarketContext root, bool value) =>
      root.copyWith(isRtl: value);
}

/// The reflection-free value descriptor for [ZfaMarketContext] (arrrrny/zorphy#1167).
final class _ZfaMarketContextDescriptor
    implements ZorphyValueDescriptor<ZfaMarketContext> {
  const _ZfaMarketContextDescriptor._();

  static final List<ZorphyDescriptorField<ZfaMarketContext, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaMarketContext, Object?>(
      'languageTag',
      (entity) => entity.languageTag,
      (entity, value) => entity.copyWith(languageTag: value as String),
    )),
    (ZorphyDescriptorField<ZfaMarketContext, Object?>(
      'countryCode',
      (entity) => entity.countryCode,
      (entity, value) => entity.copyWith(countryCode: value as String),
    )),
    (ZorphyDescriptorField<ZfaMarketContext, Object?>(
      'currencyCode',
      (entity) => entity.currencyCode,
      (entity, value) => entity.copyWith(currencyCode: value as String),
    )),
    (ZorphyDescriptorField<ZfaMarketContext, Object?>(
      'timeZoneId',
      (entity) => entity.timeZoneId,
      (entity, value) => entity.copyWith(timeZoneId: value as String),
    )),
    (ZorphyDescriptorField<ZfaMarketContext, Object?>(
      'isRtl',
      (entity) => entity.isRtl,
      (entity, value) => entity.copyWith(isRtl: value as bool),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaMarketContext.languageTagPointer,
    ZfaMarketContext.countryCodePointer,
    ZfaMarketContext.currencyCodePointer,
    ZfaMarketContext.timeZoneIdPointer,
    ZfaMarketContext.isRtlPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaMarketContext.languageTagPointer,
    ZfaMarketContext.countryCodePointer,
    ZfaMarketContext.currencyCodePointer,
    ZfaMarketContext.timeZoneIdPointer,
    ZfaMarketContext.isRtlPointer,
  ];

  String get typeName {
    return 'ZfaMarketContext';
  }

  List<ZorphyDescriptorField<ZfaMarketContext, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaMarketContext, Object?>(
        'languageTag',
        (entity) => entity.languageTag,
        (entity, value) => entity.copyWith(languageTag: value as String),
      ),
      ZorphyDescriptorField<ZfaMarketContext, Object?>(
        'countryCode',
        (entity) => entity.countryCode,
        (entity, value) => entity.copyWith(countryCode: value as String),
      ),
      ZorphyDescriptorField<ZfaMarketContext, Object?>(
        'currencyCode',
        (entity) => entity.currencyCode,
        (entity, value) => entity.copyWith(currencyCode: value as String),
      ),
      ZorphyDescriptorField<ZfaMarketContext, Object?>(
        'timeZoneId',
        (entity) => entity.timeZoneId,
        (entity, value) => entity.copyWith(timeZoneId: value as String),
      ),
      ZorphyDescriptorField<ZfaMarketContext, Object?>(
        'isRtl',
        (entity) => entity.isRtl,
        (entity, value) => entity.copyWith(isRtl: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaMarketContext entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaMarketContext> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaMarketContext.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaMarketContext, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaMarketContext, Object?>? _descriptorByPointer(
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
