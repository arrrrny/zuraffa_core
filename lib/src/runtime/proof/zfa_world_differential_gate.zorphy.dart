// dart format width=80
part of 'zfa_world_differential_gate.dart';

// ignore_for_file: type=lint
final class ZfaDiffRow implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaDiffRow({
    required this.behavior,
    required this.outcome,
    required this.worldPassed,
    required this.realPassed,
    required this.payloadsEqual,
  });

  const ZfaDiffRow.fromTrusted({
    required this.behavior,
    required this.outcome,
    required this.worldPassed,
    required this.realPassed,
    required this.payloadsEqual,
  });

  final String behavior;

  final ZfaDiffClass outcome;

  final bool worldPassed;

  final bool realPassed;

  final bool payloadsEqual;

  static const ZfaDiffRowLenses lenses = ZfaDiffRowLenses();

  static const ZorphyValueDescriptor<ZfaDiffRow> descriptor =
      _ZfaDiffRowDescriptor._();

  static const String behaviorPointer = '/behavior';

  static const String outcomePointer = '/outcome';

  static const String worldPassedPointer = '/worldPassed';

  static const String realPassedPointer = '/realPassed';

  static const String payloadsEqualPointer = '/payloadsEqual';

  ZfaDiffRowCopyWith get copyWith => _ZfaDiffRowCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaDiffRow &&
        this.behavior == other.behavior &&
        this.outcome == other.outcome &&
        this.worldPassed == other.worldPassed &&
        this.realPassed == other.realPassed &&
        this.payloadsEqual == other.payloadsEqual;
  }

  @override
  int get hashCode => Object.hashAll([
    behavior,
    outcome,
    worldPassed,
    realPassed,
    payloadsEqual,
  ]);

  @override
  String toString() =>
      'ZfaDiffRow(behavior: ${behavior}, outcome: ${outcome}, worldPassed: ${worldPassed}, realPassed: ${realPassed}, payloadsEqual: ${payloadsEqual})';

  static ZorphyBoundaryResult<ZfaDiffRow> fromWire(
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
      return BoundaryErr<ZfaDiffRow>(
        targetType: 'ZfaDiffRow',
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
          'behavior',
          'outcome',
          'worldPassed',
          'realPassed',
          'payloadsEqual',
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
    final Object? raw_behavior = rawMap['behavior'];
    final String? _behavior = _boundaryAs<String>(
      raw_behavior,
      behaviorPointer,
      violations,
    );
    final Object? raw_outcome = rawMap['outcome'];
    final ZfaDiffClass? _outcome = ZorphyPatchWire.enumByName<ZfaDiffClass>(
      ZfaDiffClass.values,
      raw_outcome,
      outcomePointer,
      violations,
    );
    final Object? raw_worldPassed = rawMap['worldPassed'];
    final bool? _worldPassed = _boundaryAs<bool>(
      raw_worldPassed,
      worldPassedPointer,
      violations,
    );
    final Object? raw_realPassed = rawMap['realPassed'];
    final bool? _realPassed = _boundaryAs<bool>(
      raw_realPassed,
      realPassedPointer,
      violations,
    );
    final Object? raw_payloadsEqual = rawMap['payloadsEqual'];
    final bool? _payloadsEqual = _boundaryAs<bool>(
      raw_payloadsEqual,
      payloadsEqualPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaDiffRow>(
        targetType: 'ZfaDiffRow',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaDiffRow>(
      ZfaDiffRow.fromTrusted(
        behavior: _behavior!,
        outcome: _outcome!,
        worldPassed: _worldPassed!,
        realPassed: _realPassed!,
        payloadsEqual: _payloadsEqual!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaDiffRow',
      );
    }
    final map = <String, Object?>{};
    map['behavior'] = this.behavior;
    map['outcome'] = EnumName(this.outcome).name;
    map['worldPassed'] = this.worldPassed;
    map['realPassed'] = this.realPassed;
    map['payloadsEqual'] = this.payloadsEqual;
    return map;
  }

  static ZorphyBoundaryResult<ZfaDiffRow> fromJson(Map<String, dynamic> json) {
    return ZfaDiffRow.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaDiffRow].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaDiffRow, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      behaviorPointer => ZorphyLens<ZfaDiffRow, Object?>(
        path: behaviorPointer,
        get: (root) => root.behavior,
        set: (root, value) => root.copyWith(behavior: value as String),
      ),
      outcomePointer => ZorphyLens<ZfaDiffRow, Object?>(
        path: outcomePointer,
        get: (root) => root.outcome,
        set: (root, value) => root.copyWith(outcome: value as ZfaDiffClass),
      ),
      worldPassedPointer => ZorphyLens<ZfaDiffRow, Object?>(
        path: worldPassedPointer,
        get: (root) => root.worldPassed,
        set: (root, value) => root.copyWith(worldPassed: value as bool),
      ),
      realPassedPointer => ZorphyLens<ZfaDiffRow, Object?>(
        path: realPassedPointer,
        get: (root) => root.realPassed,
        set: (root, value) => root.copyWith(realPassed: value as bool),
      ),
      payloadsEqualPointer => ZorphyLens<ZfaDiffRow, Object?>(
        path: payloadsEqualPointer,
        get: (root) => root.payloadsEqual,
        set: (root, value) => root.copyWith(payloadsEqual: value as bool),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaDiffRowCopyWith {
  ZfaDiffRow call({
    String? behavior,
    ZfaDiffClass? outcome,
    bool? worldPassed,
    bool? realPassed,
    bool? payloadsEqual,
  });
}

final class _ZfaDiffRowCopyWith implements ZfaDiffRowCopyWith {
  const _ZfaDiffRowCopyWith(this._value);

  final ZfaDiffRow _value;

  @override
  ZfaDiffRow call({
    Object? behavior,
    Object? outcome,
    Object? worldPassed,
    Object? realPassed,
    Object? payloadsEqual,
  }) {
    _value;
    return ZfaDiffRow.fromTrusted(
      behavior: behavior == null ? _value.behavior : behavior as String,
      outcome: outcome == null ? _value.outcome : outcome as ZfaDiffClass,
      worldPassed: worldPassed == null
          ? _value.worldPassed
          : worldPassed as bool,
      realPassed: realPassed == null ? _value.realPassed : realPassed as bool,
      payloadsEqual: payloadsEqual == null
          ? _value.payloadsEqual
          : payloadsEqual as bool,
    );
  }
}

class ZfaDiffRowMockData {
  ZfaDiffRowMockData._();

  static ZfaDiffRow single({int seed = 0, int depth = 0}) {
    return ZfaDiffRow.fromTrusted(
      behavior: 'behavior-${seed}',
      outcome: ZfaDiffClass.values[seed % ZfaDiffClass.values.length],
      worldPassed: seed.isEven,
      realPassed: seed.isEven,
      payloadsEqual: (seed + 295) % 2 == 0,
    );
  }

  static ZfaDiffRow? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaDiffRow> list({int count = 10}) {
    return List<ZfaDiffRow>.generate(count, (index) => single(seed: index));
  }
}

class ZfaDiffRowWireFixtures {
  ZfaDiffRowWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaDiffRowMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('behavior'));
    maps.add(Map<String, Object?>.of(base)..['behavior'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('outcome'));
    maps.add(Map<String, Object?>.of(base)..remove('worldPassed'));
    maps.add(Map<String, Object?>.of(base)..['worldPassed'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..remove('realPassed'));
    maps.add(Map<String, Object?>.of(base)..['realPassed'] = 'not-a-bool');
    maps.add(Map<String, Object?>.of(base)..remove('payloadsEqual'));
    maps.add(Map<String, Object?>.of(base)..['payloadsEqual'] = 'not-a-bool');
    return maps;
  }
}

final class ZfaDiffReport
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaDiffReport({
    required this.rows,
    required this.unrehearsedStorms,
    required this.verdict,
  });

  ZfaDiffReport.fromTrusted({
    required List<ZfaDiffRow> rows,
    required List<String> unrehearsedStorms,
    required this.verdict,
  }) : rows = List<ZfaDiffRow>.unmodifiable(rows),
       unrehearsedStorms = List<String>.unmodifiable(unrehearsedStorms);

  final List<ZfaDiffRow> rows;

  final List<String> unrehearsedStorms;

  final ZfaDiffVerdict verdict;

  static const ZfaDiffReportLenses lenses = ZfaDiffReportLenses();

  static const ZorphyValueDescriptor<ZfaDiffReport> descriptor =
      _ZfaDiffReportDescriptor._();

  static const String rowsPointer = '/rows';

  static const String unrehearsedStormsPointer = '/unrehearsedStorms';

  static const String verdictPointer = '/verdict';

  ZfaDiffReportCopyWith get copyWith => _ZfaDiffReportCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaDiffReport &&
        ZorphyCollections.equals(this.rows, other.rows) &&
        ZorphyCollections.equals(
          this.unrehearsedStorms,
          other.unrehearsedStorms,
        ) &&
        this.verdict == other.verdict;
  }

  @override
  int get hashCode => Object.hashAll([
    ZorphyCollections.hash(rows),
    ZorphyCollections.hash(unrehearsedStorms),
    verdict,
  ]);

  @override
  String toString() =>
      'ZfaDiffReport(rows: ${rows}, unrehearsedStorms: ${unrehearsedStorms}, verdict: ${verdict})';

  static ZorphyBoundaryResult<ZfaDiffReport> fromWire(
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
      return BoundaryErr<ZfaDiffReport>(
        targetType: 'ZfaDiffReport',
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
        if (!<String>{'rows', 'unrehearsedStorms', 'verdict'}.contains(key)) {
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
    List<ZfaDiffRow>? _rows;
    final list_rows = _boundaryList(raw_rows, rowsPointer, violations);
    if (list_rows != null) {
      final decoded_rows = <ZfaDiffRow>[];
      for (var i = 0; i < list_rows.length; i++) {
        final path_rows = rowsPointer + '[$i]';
        final element_rows = _boundaryObject(
          list_rows[i],
          path_rows,
          violations,
        );
        if (element_rows != null) {
          ZfaDiffRow.fromWire(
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
    final Object? raw_unrehearsedStorms = rawMap['unrehearsedStorms'];
    List<String>? _unrehearsedStorms;
    final list_unrehearsedStorms = _boundaryList(
      raw_unrehearsedStorms,
      unrehearsedStormsPointer,
      violations,
    );
    if (list_unrehearsedStorms != null) {
      final decoded_unrehearsedStorms = <String>[];
      for (var i = 0; i < list_unrehearsedStorms.length; i++) {
        final path_unrehearsedStorms = unrehearsedStormsPointer + '[$i]';
        final element_unrehearsedStorms = _boundaryAs<String>(
          list_unrehearsedStorms[i],
          path_unrehearsedStorms,
          violations,
        );
        if (element_unrehearsedStorms != null) {
          decoded_unrehearsedStorms.add(element_unrehearsedStorms);
        }
      }
      _unrehearsedStorms = decoded_unrehearsedStorms;
    }
    final Object? raw_verdict = rawMap['verdict'];
    final ZfaDiffVerdict? _verdict = ZorphyPatchWire.enumByName<ZfaDiffVerdict>(
      ZfaDiffVerdict.values,
      raw_verdict,
      verdictPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaDiffReport>(
        targetType: 'ZfaDiffReport',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaDiffReport>(
      ZfaDiffReport.fromTrusted(
        rows: _rows!,
        unrehearsedStorms: _unrehearsedStorms!,
        verdict: _verdict!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaDiffReport',
      );
    }
    final map = <String, Object?>{};
    map['rows'] = this.rows
        .map((e) => e.toWire(depth: depth + 1, maxDepth: maxDepth))
        .toList();
    map['unrehearsedStorms'] = this.unrehearsedStorms;
    map['verdict'] = EnumName(this.verdict).name;
    return map;
  }

  static ZorphyBoundaryResult<ZfaDiffReport> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaDiffReport.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaDiffReport].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaDiffReport, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      rowsPointer => ZorphyLens<ZfaDiffReport, Object?>(
        path: rowsPointer,
        get: (root) => root.rows,
        set: (root, value) => root.copyWith(rows: value as List<ZfaDiffRow>),
      ),
      unrehearsedStormsPointer => ZorphyLens<ZfaDiffReport, Object?>(
        path: unrehearsedStormsPointer,
        get: (root) => root.unrehearsedStorms,
        set: (root, value) =>
            root.copyWith(unrehearsedStorms: value as List<String>),
      ),
      verdictPointer => ZorphyLens<ZfaDiffReport, Object?>(
        path: verdictPointer,
        get: (root) => root.verdict,
        set: (root, value) => root.copyWith(verdict: value as ZfaDiffVerdict),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaDiffReportCopyWith {
  ZfaDiffReport call({
    List<ZfaDiffRow>? rows,
    List<String>? unrehearsedStorms,
    ZfaDiffVerdict? verdict,
  });
}

final class _ZfaDiffReportCopyWith implements ZfaDiffReportCopyWith {
  const _ZfaDiffReportCopyWith(this._value);

  final ZfaDiffReport _value;

  @override
  ZfaDiffReport call({
    Object? rows,
    Object? unrehearsedStorms,
    Object? verdict,
  }) {
    _value;
    return ZfaDiffReport.fromTrusted(
      rows: rows == null ? _value.rows : rows as List<ZfaDiffRow>,
      unrehearsedStorms: unrehearsedStorms == null
          ? _value.unrehearsedStorms
          : unrehearsedStorms as List<String>,
      verdict: verdict == null ? _value.verdict : verdict as ZfaDiffVerdict,
    );
  }
}

class ZfaDiffReportMockData {
  ZfaDiffReportMockData._();

  static ZfaDiffReport single({int seed = 0, int depth = 0}) {
    if (depth > 8) {
      throw UnsupportedError(
        'ZfaDiffReportMockData cannot seed a cyclic contract graph: the nested chain is deeper than 8 levels',
      );
    }
    return ZfaDiffReport.fromTrusted(
      rows: [?ZfaDiffRowMockData.maybeSingle(seed: seed, depth: depth + 1)],
      unrehearsedStorms: ['unrehearsedstorms-${seed}'],
      verdict: ZfaDiffVerdict.values[seed % ZfaDiffVerdict.values.length],
    );
  }

  static ZfaDiffReport? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaDiffReport> list({int count = 10}) {
    return List<ZfaDiffReport>.generate(count, (index) => single(seed: index));
  }
}

class ZfaDiffReportWireFixtures {
  ZfaDiffReportWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaDiffReportMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('rows'));
    maps.add(Map<String, Object?>.of(base)..['rows'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('unrehearsedStorms'));
    maps.add(
      Map<String, Object?>.of(base)..['unrehearsedStorms'] = 'not-a-list',
    );
    maps.add(Map<String, Object?>.of(base)..remove('verdict'));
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

/// Typed lenses over [ZfaDiffRow] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaDiffRow.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaDiffRowLenses {
  const ZfaDiffRowLenses();

  ZorphyLens<ZfaDiffRow, String> get behavior =>
      const ZorphyLens<ZfaDiffRow, String>(
        path: ZfaDiffRow.behaviorPointer,
        get: _getBehavior,
        set: _setBehavior,
      );

  static String _getBehavior(ZfaDiffRow root) => root.behavior;

  static ZfaDiffRow _setBehavior(ZfaDiffRow root, String value) =>
      root.copyWith(behavior: value);

  ZorphyLens<ZfaDiffRow, ZfaDiffClass> get outcome =>
      const ZorphyLens<ZfaDiffRow, ZfaDiffClass>(
        path: ZfaDiffRow.outcomePointer,
        get: _getOutcome,
        set: _setOutcome,
      );

  static ZfaDiffClass _getOutcome(ZfaDiffRow root) => root.outcome;

  static ZfaDiffRow _setOutcome(ZfaDiffRow root, ZfaDiffClass value) =>
      root.copyWith(outcome: value);

  ZorphyLens<ZfaDiffRow, bool> get worldPassed =>
      const ZorphyLens<ZfaDiffRow, bool>(
        path: ZfaDiffRow.worldPassedPointer,
        get: _getWorldPassed,
        set: _setWorldPassed,
      );

  static bool _getWorldPassed(ZfaDiffRow root) => root.worldPassed;

  static ZfaDiffRow _setWorldPassed(ZfaDiffRow root, bool value) =>
      root.copyWith(worldPassed: value);

  ZorphyLens<ZfaDiffRow, bool> get realPassed =>
      const ZorphyLens<ZfaDiffRow, bool>(
        path: ZfaDiffRow.realPassedPointer,
        get: _getRealPassed,
        set: _setRealPassed,
      );

  static bool _getRealPassed(ZfaDiffRow root) => root.realPassed;

  static ZfaDiffRow _setRealPassed(ZfaDiffRow root, bool value) =>
      root.copyWith(realPassed: value);

  ZorphyLens<ZfaDiffRow, bool> get payloadsEqual =>
      const ZorphyLens<ZfaDiffRow, bool>(
        path: ZfaDiffRow.payloadsEqualPointer,
        get: _getPayloadsEqual,
        set: _setPayloadsEqual,
      );

  static bool _getPayloadsEqual(ZfaDiffRow root) => root.payloadsEqual;

  static ZfaDiffRow _setPayloadsEqual(ZfaDiffRow root, bool value) =>
      root.copyWith(payloadsEqual: value);
}

/// Typed lenses over [ZfaDiffReport] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaDiffReport.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaDiffReportLenses {
  const ZfaDiffReportLenses();

  ZorphyLens<ZfaDiffReport, List<ZfaDiffRow>> get rows =>
      const ZorphyLens<ZfaDiffReport, List<ZfaDiffRow>>(
        path: ZfaDiffReport.rowsPointer,
        get: _getRows,
        set: _setRows,
      );

  static List<ZfaDiffRow> _getRows(ZfaDiffReport root) => root.rows;

  static ZfaDiffReport _setRows(ZfaDiffReport root, List<ZfaDiffRow> value) =>
      root.copyWith(rows: value);

  ZorphyLens<ZfaDiffReport, List<String>> get unrehearsedStorms =>
      const ZorphyLens<ZfaDiffReport, List<String>>(
        path: ZfaDiffReport.unrehearsedStormsPointer,
        get: _getUnrehearsedStorms,
        set: _setUnrehearsedStorms,
      );

  static List<String> _getUnrehearsedStorms(ZfaDiffReport root) =>
      root.unrehearsedStorms;

  static ZfaDiffReport _setUnrehearsedStorms(
    ZfaDiffReport root,
    List<String> value,
  ) => root.copyWith(unrehearsedStorms: value);

  ZorphyLens<ZfaDiffReport, ZfaDiffVerdict> get verdict =>
      const ZorphyLens<ZfaDiffReport, ZfaDiffVerdict>(
        path: ZfaDiffReport.verdictPointer,
        get: _getVerdict,
        set: _setVerdict,
      );

  static ZfaDiffVerdict _getVerdict(ZfaDiffReport root) => root.verdict;

  static ZfaDiffReport _setVerdict(ZfaDiffReport root, ZfaDiffVerdict value) =>
      root.copyWith(verdict: value);
}

/// Typed field descriptors over [ZfaDiffRow] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaDiffRowFields.all`.
abstract final class ZfaDiffRowFields {
  static const ZorphyField<ZfaDiffRow, String> behavior =
      ZorphyField<ZfaDiffRow, String>(
        name: 'behavior',
        jsonKey: 'behavior',
        pointer: ZfaDiffRow.behaviorPointer,
        get: _getBehavior,
        set: _setBehavior,
      );

  static const ZorphyField<ZfaDiffRow, ZfaDiffClass> outcome =
      ZorphyField<ZfaDiffRow, ZfaDiffClass>(
        name: 'outcome',
        jsonKey: 'outcome',
        pointer: ZfaDiffRow.outcomePointer,
        get: _getOutcome,
        set: _setOutcome,
      );

  static const ZorphyField<ZfaDiffRow, bool> worldPassed =
      ZorphyField<ZfaDiffRow, bool>(
        name: 'worldPassed',
        jsonKey: 'worldPassed',
        pointer: ZfaDiffRow.worldPassedPointer,
        get: _getWorldPassed,
        set: _setWorldPassed,
      );

  static const ZorphyField<ZfaDiffRow, bool> realPassed =
      ZorphyField<ZfaDiffRow, bool>(
        name: 'realPassed',
        jsonKey: 'realPassed',
        pointer: ZfaDiffRow.realPassedPointer,
        get: _getRealPassed,
        set: _setRealPassed,
      );

  static const ZorphyField<ZfaDiffRow, bool> payloadsEqual =
      ZorphyField<ZfaDiffRow, bool>(
        name: 'payloadsEqual',
        jsonKey: 'payloadsEqual',
        pointer: ZfaDiffRow.payloadsEqualPointer,
        get: _getPayloadsEqual,
        set: _setPayloadsEqual,
      );

  static final List<ZorphyField<ZfaDiffRow, Object?>> all = List.unmodifiable([
    behavior.asObject,
    outcome.asObject,
    worldPassed.asObject,
    realPassed.asObject,
    payloadsEqual.asObject,
  ]);

  static String _getBehavior(ZfaDiffRow root) => root.behavior;

  static ZfaDiffRow _setBehavior(ZfaDiffRow root, String value) =>
      root.copyWith(behavior: value);

  static ZfaDiffClass _getOutcome(ZfaDiffRow root) => root.outcome;

  static ZfaDiffRow _setOutcome(ZfaDiffRow root, ZfaDiffClass value) =>
      root.copyWith(outcome: value);

  static bool _getWorldPassed(ZfaDiffRow root) => root.worldPassed;

  static ZfaDiffRow _setWorldPassed(ZfaDiffRow root, bool value) =>
      root.copyWith(worldPassed: value);

  static bool _getRealPassed(ZfaDiffRow root) => root.realPassed;

  static ZfaDiffRow _setRealPassed(ZfaDiffRow root, bool value) =>
      root.copyWith(realPassed: value);

  static bool _getPayloadsEqual(ZfaDiffRow root) => root.payloadsEqual;

  static ZfaDiffRow _setPayloadsEqual(ZfaDiffRow root, bool value) =>
      root.copyWith(payloadsEqual: value);
}

/// Typed field descriptors over [ZfaDiffReport] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaDiffReportFields.all`.
abstract final class ZfaDiffReportFields {
  static const ZorphyField<ZfaDiffReport, List<ZfaDiffRow>> rows =
      ZorphyField<ZfaDiffReport, List<ZfaDiffRow>>(
        name: 'rows',
        jsonKey: 'rows',
        pointer: ZfaDiffReport.rowsPointer,
        get: _getRows,
        set: _setRows,
      );

  static const ZorphyField<ZfaDiffReport, List<String>> unrehearsedStorms =
      ZorphyField<ZfaDiffReport, List<String>>(
        name: 'unrehearsedStorms',
        jsonKey: 'unrehearsedStorms',
        pointer: ZfaDiffReport.unrehearsedStormsPointer,
        get: _getUnrehearsedStorms,
        set: _setUnrehearsedStorms,
      );

  static const ZorphyField<ZfaDiffReport, ZfaDiffVerdict> verdict =
      ZorphyField<ZfaDiffReport, ZfaDiffVerdict>(
        name: 'verdict',
        jsonKey: 'verdict',
        pointer: ZfaDiffReport.verdictPointer,
        get: _getVerdict,
        set: _setVerdict,
      );

  static final List<ZorphyField<ZfaDiffReport, Object?>> all =
      List.unmodifiable([
        rows.asObject,
        unrehearsedStorms.asObject,
        verdict.asObject,
      ]);

  static List<ZfaDiffRow> _getRows(ZfaDiffReport root) => root.rows;

  static ZfaDiffReport _setRows(ZfaDiffReport root, List<ZfaDiffRow> value) =>
      root.copyWith(rows: value);

  static List<String> _getUnrehearsedStorms(ZfaDiffReport root) =>
      root.unrehearsedStorms;

  static ZfaDiffReport _setUnrehearsedStorms(
    ZfaDiffReport root,
    List<String> value,
  ) => root.copyWith(unrehearsedStorms: value);

  static ZfaDiffVerdict _getVerdict(ZfaDiffReport root) => root.verdict;

  static ZfaDiffReport _setVerdict(ZfaDiffReport root, ZfaDiffVerdict value) =>
      root.copyWith(verdict: value);
}

/// The reflection-free value descriptor for [ZfaDiffRow] (arrrrny/zorphy#1167).
final class _ZfaDiffRowDescriptor implements ZorphyValueDescriptor<ZfaDiffRow> {
  const _ZfaDiffRowDescriptor._();

  static final List<ZorphyDescriptorField<ZfaDiffRow, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaDiffRow, Object?>(
      'behavior',
      (entity) => entity.behavior,
      (entity, value) => entity.copyWith(behavior: value as String),
    )),
    (ZorphyDescriptorField<ZfaDiffRow, Object?>(
      'outcome',
      (entity) => entity.outcome,
      (entity, value) => entity.copyWith(outcome: value as ZfaDiffClass),
    )),
    (ZorphyDescriptorField<ZfaDiffRow, Object?>(
      'worldPassed',
      (entity) => entity.worldPassed,
      (entity, value) => entity.copyWith(worldPassed: value as bool),
    )),
    (ZorphyDescriptorField<ZfaDiffRow, Object?>(
      'realPassed',
      (entity) => entity.realPassed,
      (entity, value) => entity.copyWith(realPassed: value as bool),
    )),
    (ZorphyDescriptorField<ZfaDiffRow, Object?>(
      'payloadsEqual',
      (entity) => entity.payloadsEqual,
      (entity, value) => entity.copyWith(payloadsEqual: value as bool),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaDiffRow.behaviorPointer,
    ZfaDiffRow.outcomePointer,
    ZfaDiffRow.worldPassedPointer,
    ZfaDiffRow.realPassedPointer,
    ZfaDiffRow.payloadsEqualPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaDiffRow.behaviorPointer,
    ZfaDiffRow.outcomePointer,
    ZfaDiffRow.worldPassedPointer,
    ZfaDiffRow.realPassedPointer,
    ZfaDiffRow.payloadsEqualPointer,
  ];

  String get typeName {
    return 'ZfaDiffRow';
  }

  List<ZorphyDescriptorField<ZfaDiffRow, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaDiffRow, Object?>(
        'behavior',
        (entity) => entity.behavior,
        (entity, value) => entity.copyWith(behavior: value as String),
      ),
      ZorphyDescriptorField<ZfaDiffRow, Object?>(
        'outcome',
        (entity) => entity.outcome,
        (entity, value) => entity.copyWith(outcome: value as ZfaDiffClass),
      ),
      ZorphyDescriptorField<ZfaDiffRow, Object?>(
        'worldPassed',
        (entity) => entity.worldPassed,
        (entity, value) => entity.copyWith(worldPassed: value as bool),
      ),
      ZorphyDescriptorField<ZfaDiffRow, Object?>(
        'realPassed',
        (entity) => entity.realPassed,
        (entity, value) => entity.copyWith(realPassed: value as bool),
      ),
      ZorphyDescriptorField<ZfaDiffRow, Object?>(
        'payloadsEqual',
        (entity) => entity.payloadsEqual,
        (entity, value) => entity.copyWith(payloadsEqual: value as bool),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaDiffRow entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaDiffRow> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaDiffRow.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaDiffRow, Object?>? fieldByPath(String jsonPointer) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaDiffRow, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [ZfaDiffReport] (arrrrny/zorphy#1167).
final class _ZfaDiffReportDescriptor
    implements ZorphyValueDescriptor<ZfaDiffReport> {
  const _ZfaDiffReportDescriptor._();

  static final List<ZorphyDescriptorField<ZfaDiffReport, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaDiffReport, Object?>(
      'rows',
      (entity) => entity.rows,
      (entity, value) => entity.copyWith(rows: value as List<ZfaDiffRow>),
    )),
    (ZorphyDescriptorField<ZfaDiffReport, Object?>(
      'unrehearsedStorms',
      (entity) => entity.unrehearsedStorms,
      (entity, value) =>
          entity.copyWith(unrehearsedStorms: value as List<String>),
    )),
    (ZorphyDescriptorField<ZfaDiffReport, Object?>(
      'verdict',
      (entity) => entity.verdict,
      (entity, value) => entity.copyWith(verdict: value as ZfaDiffVerdict),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaDiffReport.rowsPointer,
    ZfaDiffReport.unrehearsedStormsPointer,
    ZfaDiffReport.verdictPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaDiffReport.rowsPointer,
    ZfaDiffReport.unrehearsedStormsPointer,
    ZfaDiffReport.verdictPointer,
  ];

  String get typeName {
    return 'ZfaDiffReport';
  }

  List<ZorphyDescriptorField<ZfaDiffReport, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaDiffReport, Object?>(
        'rows',
        (entity) => entity.rows,
        (entity, value) => entity.copyWith(rows: value as List<ZfaDiffRow>),
      ),
      ZorphyDescriptorField<ZfaDiffReport, Object?>(
        'unrehearsedStorms',
        (entity) => entity.unrehearsedStorms,
        (entity, value) =>
            entity.copyWith(unrehearsedStorms: value as List<String>),
      ),
      ZorphyDescriptorField<ZfaDiffReport, Object?>(
        'verdict',
        (entity) => entity.verdict,
        (entity, value) => entity.copyWith(verdict: value as ZfaDiffVerdict),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaDiffReport entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaDiffReport> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaDiffReport.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaDiffReport, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaDiffReport, Object?>? _descriptorByPointer(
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
