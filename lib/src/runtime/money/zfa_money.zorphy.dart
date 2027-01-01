// dart format width=80
part of 'zfa_money.dart';

// ignore_for_file: type=lint
final class ZfaMoney implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaMoney({required this.amountMinor, required this.currencyCode});

  const ZfaMoney.fromTrusted({
    required this.amountMinor,
    required this.currencyCode,
  });

  final int amountMinor;

  final String currencyCode;

  static const ZfaMoneyLenses lenses = ZfaMoneyLenses();

  static const ZorphyValueDescriptor<ZfaMoney> descriptor =
      _ZfaMoneyDescriptor._();

  static const String amountMinorPointer = '/amountMinor';

  static const String currencyCodePointer = '/currencyCode';

  ZfaMoneyCopyWith get copyWith => _ZfaMoneyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaMoney &&
        this.amountMinor == other.amountMinor &&
        this.currencyCode == other.currencyCode;
  }

  @override
  int get hashCode => Object.hashAll([amountMinor, currencyCode]);

  @override
  String toString() =>
      'ZfaMoney(amountMinor: ${amountMinor}, currencyCode: ${currencyCode})';

  static ZorphyBoundaryResult<ZfaMoney> fromWire(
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
      return BoundaryErr<ZfaMoney>(
        targetType: 'ZfaMoney',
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
        if (!<String>{'amountMinor', 'currencyCode'}.contains(key)) {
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
    final Object? raw_amountMinor = rawMap['amountMinor'];
    final int? _amountMinor = _boundaryAs<int>(
      raw_amountMinor,
      amountMinorPointer,
      violations,
    );
    final Object? raw_currencyCode = rawMap['currencyCode'];
    final String? _currencyCode = _boundaryAs<String>(
      raw_currencyCode,
      currencyCodePointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaMoney>(
        targetType: 'ZfaMoney',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaMoney>(
      ZfaMoney.fromTrusted(
        amountMinor: _amountMinor!,
        currencyCode: _currencyCode!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaMoney',
      );
    }
    final map = <String, Object?>{};
    map['amountMinor'] = this.amountMinor;
    map['currencyCode'] = this.currencyCode;
    return map;
  }

  static ZorphyBoundaryResult<ZfaMoney> fromJson(Map<String, dynamic> json) {
    return ZfaMoney.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaMoney].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaMoney, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      amountMinorPointer => ZorphyLens<ZfaMoney, Object?>(
        path: amountMinorPointer,
        get: (root) => root.amountMinor,
        set: (root, value) => root.copyWith(amountMinor: value as int),
      ),
      currencyCodePointer => ZorphyLens<ZfaMoney, Object?>(
        path: currencyCodePointer,
        get: (root) => root.currencyCode,
        set: (root, value) => root.copyWith(currencyCode: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaMoneyCopyWith {
  ZfaMoney call({int? amountMinor, String? currencyCode});
}

final class _ZfaMoneyCopyWith implements ZfaMoneyCopyWith {
  const _ZfaMoneyCopyWith(this._value);

  final ZfaMoney _value;

  @override
  ZfaMoney call({Object? amountMinor, Object? currencyCode}) {
    _value;
    return ZfaMoney.fromTrusted(
      amountMinor: amountMinor == null
          ? _value.amountMinor
          : amountMinor as int,
      currencyCode: currencyCode == null
          ? _value.currencyCode
          : currencyCode as String,
    );
  }
}

class ZfaMoneyMockData {
  ZfaMoneyMockData._();

  static ZfaMoney single({int seed = 0, int depth = 0}) {
    return ZfaMoney.fromTrusted(
      amountMinor: seed % 97 + 637,
      currencyCode: 'currencycode-${seed}',
    );
  }

  static ZfaMoney? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaMoney> list({int count = 10}) {
    return List<ZfaMoney>.generate(count, (index) => single(seed: index));
  }
}

class ZfaMoneyWireFixtures {
  ZfaMoneyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaMoneyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('amountMinor'));
    maps.add(Map<String, Object?>.of(base)..['amountMinor'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('currencyCode'));
    maps.add(Map<String, Object?>.of(base)..['currencyCode'] = 12345);
    return maps;
  }
}

final class ZfaFxRate implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaFxRate({required this.numerator, required this.denominator});

  const ZfaFxRate.fromTrusted({
    required this.numerator,
    required this.denominator,
  });

  final int numerator;

  final int denominator;

  static const ZfaFxRateLenses lenses = ZfaFxRateLenses();

  static const ZorphyValueDescriptor<ZfaFxRate> descriptor =
      _ZfaFxRateDescriptor._();

  static const String numeratorPointer = '/numerator';

  static const String denominatorPointer = '/denominator';

  ZfaFxRateCopyWith get copyWith => _ZfaFxRateCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaFxRate &&
        this.numerator == other.numerator &&
        this.denominator == other.denominator;
  }

  @override
  int get hashCode => Object.hashAll([numerator, denominator]);

  @override
  String toString() =>
      'ZfaFxRate(numerator: ${numerator}, denominator: ${denominator})';

  static ZorphyBoundaryResult<ZfaFxRate> fromWire(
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
      return BoundaryErr<ZfaFxRate>(
        targetType: 'ZfaFxRate',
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
        if (!<String>{'numerator', 'denominator'}.contains(key)) {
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
    final Object? raw_numerator = rawMap['numerator'];
    final int? _numerator = _boundaryAs<int>(
      raw_numerator,
      numeratorPointer,
      violations,
    );
    final Object? raw_denominator = rawMap['denominator'];
    final int? _denominator = _boundaryAs<int>(
      raw_denominator,
      denominatorPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaFxRate>(
        targetType: 'ZfaFxRate',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaFxRate>(
      ZfaFxRate.fromTrusted(numerator: _numerator!, denominator: _denominator!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaFxRate',
      );
    }
    final map = <String, Object?>{};
    map['numerator'] = this.numerator;
    map['denominator'] = this.denominator;
    return map;
  }

  static ZorphyBoundaryResult<ZfaFxRate> fromJson(Map<String, dynamic> json) {
    return ZfaFxRate.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaFxRate].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaFxRate, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      numeratorPointer => ZorphyLens<ZfaFxRate, Object?>(
        path: numeratorPointer,
        get: (root) => root.numerator,
        set: (root, value) => root.copyWith(numerator: value as int),
      ),
      denominatorPointer => ZorphyLens<ZfaFxRate, Object?>(
        path: denominatorPointer,
        get: (root) => root.denominator,
        set: (root, value) => root.copyWith(denominator: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaFxRateCopyWith {
  ZfaFxRate call({int? numerator, int? denominator});
}

final class _ZfaFxRateCopyWith implements ZfaFxRateCopyWith {
  const _ZfaFxRateCopyWith(this._value);

  final ZfaFxRate _value;

  @override
  ZfaFxRate call({Object? numerator, Object? denominator}) {
    _value;
    return ZfaFxRate.fromTrusted(
      numerator: numerator == null ? _value.numerator : numerator as int,
      denominator: denominator == null
          ? _value.denominator
          : denominator as int,
    );
  }
}

class ZfaFxRateMockData {
  ZfaFxRateMockData._();

  static ZfaFxRate single({int seed = 0, int depth = 0}) {
    return ZfaFxRate.fromTrusted(
      numerator: seed % 97 + 129,
      denominator: seed % 97 + 854,
    );
  }

  static ZfaFxRate? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaFxRate> list({int count = 10}) {
    return List<ZfaFxRate>.generate(count, (index) => single(seed: index));
  }
}

class ZfaFxRateWireFixtures {
  ZfaFxRateWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaFxRateMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('numerator'));
    maps.add(Map<String, Object?>.of(base)..['numerator'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('denominator'));
    maps.add(Map<String, Object?>.of(base)..['denominator'] = 'not-an-int');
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

/// Typed lenses over [ZfaMoney] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaMoney.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaMoneyLenses {
  const ZfaMoneyLenses();

  ZorphyLens<ZfaMoney, int> get amountMinor => const ZorphyLens<ZfaMoney, int>(
    path: ZfaMoney.amountMinorPointer,
    get: _getAmountMinor,
    set: _setAmountMinor,
  );

  static int _getAmountMinor(ZfaMoney root) => root.amountMinor;

  static ZfaMoney _setAmountMinor(ZfaMoney root, int value) =>
      root.copyWith(amountMinor: value);

  ZorphyLens<ZfaMoney, String> get currencyCode =>
      const ZorphyLens<ZfaMoney, String>(
        path: ZfaMoney.currencyCodePointer,
        get: _getCurrencyCode,
        set: _setCurrencyCode,
      );

  static String _getCurrencyCode(ZfaMoney root) => root.currencyCode;

  static ZfaMoney _setCurrencyCode(ZfaMoney root, String value) =>
      root.copyWith(currencyCode: value);
}

/// Typed lenses over [ZfaFxRate] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaFxRate.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaFxRateLenses {
  const ZfaFxRateLenses();

  ZorphyLens<ZfaFxRate, int> get numerator => const ZorphyLens<ZfaFxRate, int>(
    path: ZfaFxRate.numeratorPointer,
    get: _getNumerator,
    set: _setNumerator,
  );

  static int _getNumerator(ZfaFxRate root) => root.numerator;

  static ZfaFxRate _setNumerator(ZfaFxRate root, int value) =>
      root.copyWith(numerator: value);

  ZorphyLens<ZfaFxRate, int> get denominator =>
      const ZorphyLens<ZfaFxRate, int>(
        path: ZfaFxRate.denominatorPointer,
        get: _getDenominator,
        set: _setDenominator,
      );

  static int _getDenominator(ZfaFxRate root) => root.denominator;

  static ZfaFxRate _setDenominator(ZfaFxRate root, int value) =>
      root.copyWith(denominator: value);
}

/// Typed field descriptors over [ZfaMoney] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaMoneyFields.all`.
abstract final class ZfaMoneyFields {
  static const ZorphyField<ZfaMoney, int> amountMinor =
      ZorphyField<ZfaMoney, int>(
        name: 'amountMinor',
        jsonKey: 'amountMinor',
        pointer: ZfaMoney.amountMinorPointer,
        get: _getAmountMinor,
        set: _setAmountMinor,
      );

  static const ZorphyField<ZfaMoney, String> currencyCode =
      ZorphyField<ZfaMoney, String>(
        name: 'currencyCode',
        jsonKey: 'currencyCode',
        pointer: ZfaMoney.currencyCodePointer,
        get: _getCurrencyCode,
        set: _setCurrencyCode,
      );

  static final List<ZorphyField<ZfaMoney, Object?>> all = List.unmodifiable([
    amountMinor.asObject,
    currencyCode.asObject,
  ]);

  static int _getAmountMinor(ZfaMoney root) => root.amountMinor;

  static ZfaMoney _setAmountMinor(ZfaMoney root, int value) =>
      root.copyWith(amountMinor: value);

  static String _getCurrencyCode(ZfaMoney root) => root.currencyCode;

  static ZfaMoney _setCurrencyCode(ZfaMoney root, String value) =>
      root.copyWith(currencyCode: value);
}

/// Typed field descriptors over [ZfaFxRate] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaFxRateFields.all`.
abstract final class ZfaFxRateFields {
  static const ZorphyField<ZfaFxRate, int> numerator =
      ZorphyField<ZfaFxRate, int>(
        name: 'numerator',
        jsonKey: 'numerator',
        pointer: ZfaFxRate.numeratorPointer,
        get: _getNumerator,
        set: _setNumerator,
      );

  static const ZorphyField<ZfaFxRate, int> denominator =
      ZorphyField<ZfaFxRate, int>(
        name: 'denominator',
        jsonKey: 'denominator',
        pointer: ZfaFxRate.denominatorPointer,
        get: _getDenominator,
        set: _setDenominator,
      );

  static final List<ZorphyField<ZfaFxRate, Object?>> all = List.unmodifiable([
    numerator.asObject,
    denominator.asObject,
  ]);

  static int _getNumerator(ZfaFxRate root) => root.numerator;

  static ZfaFxRate _setNumerator(ZfaFxRate root, int value) =>
      root.copyWith(numerator: value);

  static int _getDenominator(ZfaFxRate root) => root.denominator;

  static ZfaFxRate _setDenominator(ZfaFxRate root, int value) =>
      root.copyWith(denominator: value);
}

/// The reflection-free value descriptor for [ZfaMoney] (arrrrny/zorphy#1167).
final class _ZfaMoneyDescriptor implements ZorphyValueDescriptor<ZfaMoney> {
  const _ZfaMoneyDescriptor._();

  static final List<ZorphyDescriptorField<ZfaMoney, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaMoney, Object?>(
      'amountMinor',
      (entity) => entity.amountMinor,
      (entity, value) => entity.copyWith(amountMinor: value as int),
    )),
    (ZorphyDescriptorField<ZfaMoney, Object?>(
      'currencyCode',
      (entity) => entity.currencyCode,
      (entity, value) => entity.copyWith(currencyCode: value as String),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaMoney.amountMinorPointer,
    ZfaMoney.currencyCodePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaMoney.amountMinorPointer,
    ZfaMoney.currencyCodePointer,
  ];

  String get typeName {
    return 'ZfaMoney';
  }

  List<ZorphyDescriptorField<ZfaMoney, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaMoney, Object?>(
        'amountMinor',
        (entity) => entity.amountMinor,
        (entity, value) => entity.copyWith(amountMinor: value as int),
      ),
      ZorphyDescriptorField<ZfaMoney, Object?>(
        'currencyCode',
        (entity) => entity.currencyCode,
        (entity, value) => entity.copyWith(currencyCode: value as String),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaMoney entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaMoney> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaMoney.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaMoney, Object?>? fieldByPath(String jsonPointer) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaMoney, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [ZfaFxRate] (arrrrny/zorphy#1167).
final class _ZfaFxRateDescriptor implements ZorphyValueDescriptor<ZfaFxRate> {
  const _ZfaFxRateDescriptor._();

  static final List<ZorphyDescriptorField<ZfaFxRate, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaFxRate, Object?>(
      'numerator',
      (entity) => entity.numerator,
      (entity, value) => entity.copyWith(numerator: value as int),
    )),
    (ZorphyDescriptorField<ZfaFxRate, Object?>(
      'denominator',
      (entity) => entity.denominator,
      (entity, value) => entity.copyWith(denominator: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaFxRate.numeratorPointer,
    ZfaFxRate.denominatorPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaFxRate.numeratorPointer,
    ZfaFxRate.denominatorPointer,
  ];

  String get typeName {
    return 'ZfaFxRate';
  }

  List<ZorphyDescriptorField<ZfaFxRate, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaFxRate, Object?>(
        'numerator',
        (entity) => entity.numerator,
        (entity, value) => entity.copyWith(numerator: value as int),
      ),
      ZorphyDescriptorField<ZfaFxRate, Object?>(
        'denominator',
        (entity) => entity.denominator,
        (entity, value) => entity.copyWith(denominator: value as int),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaFxRate entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaFxRate> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaFxRate.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaFxRate, Object?>? fieldByPath(String jsonPointer) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaFxRate, Object?>? _descriptorByPointer(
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
