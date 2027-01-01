// dart format width=80
part of 'zfa_proof_suite.dart';

// ignore_for_file: type=lint
final class ZfaProofSuiteReport
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaProofSuiteReport({
    required this.flows,
    required this.totalMutants,
    required this.survivingIds,
    required this.emptyFlows,
  });

  ZfaProofSuiteReport.fromTrusted({
    required List<String> flows,
    required this.totalMutants,
    required List<String> survivingIds,
    required List<String> emptyFlows,
  }) : flows = List<String>.unmodifiable(flows),
       survivingIds = List<String>.unmodifiable(survivingIds),
       emptyFlows = List<String>.unmodifiable(emptyFlows);

  final List<String> flows;

  final int totalMutants;

  final List<String> survivingIds;

  final List<String> emptyFlows;

  static const ZfaProofSuiteReportLenses lenses = ZfaProofSuiteReportLenses();

  static const ZorphyValueDescriptor<ZfaProofSuiteReport> descriptor =
      _ZfaProofSuiteReportDescriptor._();

  static const String flowsPointer = '/flows';

  static const String totalMutantsPointer = '/totalMutants';

  static const String survivingIdsPointer = '/survivingIds';

  static const String emptyFlowsPointer = '/emptyFlows';

  ZfaProofSuiteReportCopyWith get copyWith =>
      _ZfaProofSuiteReportCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaProofSuiteReport &&
        ZorphyCollections.equals(this.flows, other.flows) &&
        this.totalMutants == other.totalMutants &&
        ZorphyCollections.equals(this.survivingIds, other.survivingIds) &&
        ZorphyCollections.equals(this.emptyFlows, other.emptyFlows);
  }

  @override
  int get hashCode => Object.hashAll([
    ZorphyCollections.hash(flows),
    totalMutants,
    ZorphyCollections.hash(survivingIds),
    ZorphyCollections.hash(emptyFlows),
  ]);

  @override
  String toString() =>
      'ZfaProofSuiteReport(flows: ${flows}, totalMutants: ${totalMutants}, survivingIds: ${survivingIds}, emptyFlows: ${emptyFlows})';

  static ZorphyBoundaryResult<ZfaProofSuiteReport> fromWire(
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
      return BoundaryErr<ZfaProofSuiteReport>(
        targetType: 'ZfaProofSuiteReport',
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
          'flows',
          'totalMutants',
          'survivingIds',
          'emptyFlows',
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
    final Object? raw_flows = rawMap['flows'];
    List<String>? _flows;
    final list_flows = _boundaryList(raw_flows, flowsPointer, violations);
    if (list_flows != null) {
      final decoded_flows = <String>[];
      for (var i = 0; i < list_flows.length; i++) {
        final path_flows = flowsPointer + '[$i]';
        final element_flows = _boundaryAs<String>(
          list_flows[i],
          path_flows,
          violations,
        );
        if (element_flows != null) {
          decoded_flows.add(element_flows);
        }
      }
      _flows = decoded_flows;
    }
    final Object? raw_totalMutants = rawMap['totalMutants'];
    final int? _totalMutants = _boundaryAs<int>(
      raw_totalMutants,
      totalMutantsPointer,
      violations,
    );
    final Object? raw_survivingIds = rawMap['survivingIds'];
    List<String>? _survivingIds;
    final list_survivingIds = _boundaryList(
      raw_survivingIds,
      survivingIdsPointer,
      violations,
    );
    if (list_survivingIds != null) {
      final decoded_survivingIds = <String>[];
      for (var i = 0; i < list_survivingIds.length; i++) {
        final path_survivingIds = survivingIdsPointer + '[$i]';
        final element_survivingIds = _boundaryAs<String>(
          list_survivingIds[i],
          path_survivingIds,
          violations,
        );
        if (element_survivingIds != null) {
          decoded_survivingIds.add(element_survivingIds);
        }
      }
      _survivingIds = decoded_survivingIds;
    }
    final Object? raw_emptyFlows = rawMap['emptyFlows'];
    List<String>? _emptyFlows;
    final list_emptyFlows = _boundaryList(
      raw_emptyFlows,
      emptyFlowsPointer,
      violations,
    );
    if (list_emptyFlows != null) {
      final decoded_emptyFlows = <String>[];
      for (var i = 0; i < list_emptyFlows.length; i++) {
        final path_emptyFlows = emptyFlowsPointer + '[$i]';
        final element_emptyFlows = _boundaryAs<String>(
          list_emptyFlows[i],
          path_emptyFlows,
          violations,
        );
        if (element_emptyFlows != null) {
          decoded_emptyFlows.add(element_emptyFlows);
        }
      }
      _emptyFlows = decoded_emptyFlows;
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaProofSuiteReport>(
        targetType: 'ZfaProofSuiteReport',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaProofSuiteReport>(
      ZfaProofSuiteReport.fromTrusted(
        flows: _flows!,
        totalMutants: _totalMutants!,
        survivingIds: _survivingIds!,
        emptyFlows: _emptyFlows!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaProofSuiteReport',
      );
    }
    final map = <String, Object?>{};
    map['flows'] = this.flows;
    map['totalMutants'] = this.totalMutants;
    map['survivingIds'] = this.survivingIds;
    map['emptyFlows'] = this.emptyFlows;
    return map;
  }

  static ZorphyBoundaryResult<ZfaProofSuiteReport> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaProofSuiteReport.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaProofSuiteReport].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaProofSuiteReport, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      flowsPointer => ZorphyLens<ZfaProofSuiteReport, Object?>(
        path: flowsPointer,
        get: (root) => root.flows,
        set: (root, value) => root.copyWith(flows: value as List<String>),
      ),
      totalMutantsPointer => ZorphyLens<ZfaProofSuiteReport, Object?>(
        path: totalMutantsPointer,
        get: (root) => root.totalMutants,
        set: (root, value) => root.copyWith(totalMutants: value as int),
      ),
      survivingIdsPointer => ZorphyLens<ZfaProofSuiteReport, Object?>(
        path: survivingIdsPointer,
        get: (root) => root.survivingIds,
        set: (root, value) =>
            root.copyWith(survivingIds: value as List<String>),
      ),
      emptyFlowsPointer => ZorphyLens<ZfaProofSuiteReport, Object?>(
        path: emptyFlowsPointer,
        get: (root) => root.emptyFlows,
        set: (root, value) => root.copyWith(emptyFlows: value as List<String>),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaProofSuiteReportCopyWith {
  ZfaProofSuiteReport call({
    List<String>? flows,
    int? totalMutants,
    List<String>? survivingIds,
    List<String>? emptyFlows,
  });
}

final class _ZfaProofSuiteReportCopyWith
    implements ZfaProofSuiteReportCopyWith {
  const _ZfaProofSuiteReportCopyWith(this._value);

  final ZfaProofSuiteReport _value;

  @override
  ZfaProofSuiteReport call({
    Object? flows,
    Object? totalMutants,
    Object? survivingIds,
    Object? emptyFlows,
  }) {
    _value;
    return ZfaProofSuiteReport.fromTrusted(
      flows: flows == null ? _value.flows : flows as List<String>,
      totalMutants: totalMutants == null
          ? _value.totalMutants
          : totalMutants as int,
      survivingIds: survivingIds == null
          ? _value.survivingIds
          : survivingIds as List<String>,
      emptyFlows: emptyFlows == null
          ? _value.emptyFlows
          : emptyFlows as List<String>,
    );
  }
}

class ZfaProofSuiteReportMockData {
  ZfaProofSuiteReportMockData._();

  static ZfaProofSuiteReport single({int seed = 0, int depth = 0}) {
    return ZfaProofSuiteReport.fromTrusted(
      flows: ['flows-${seed}'],
      totalMutants: seed % 97 + 596,
      survivingIds: ['survivingids-${seed}'],
      emptyFlows: ['emptyflows-${seed}'],
    );
  }

  static ZfaProofSuiteReport? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaProofSuiteReport> list({int count = 10}) {
    return List<ZfaProofSuiteReport>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaProofSuiteReportWireFixtures {
  ZfaProofSuiteReportWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaProofSuiteReportMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('flows'));
    maps.add(Map<String, Object?>.of(base)..['flows'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('totalMutants'));
    maps.add(Map<String, Object?>.of(base)..['totalMutants'] = 'not-an-int');
    maps.add(Map<String, Object?>.of(base)..remove('survivingIds'));
    maps.add(Map<String, Object?>.of(base)..['survivingIds'] = 'not-a-list');
    maps.add(Map<String, Object?>.of(base)..remove('emptyFlows'));
    maps.add(Map<String, Object?>.of(base)..['emptyFlows'] = 'not-a-list');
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

/// Typed lenses over [ZfaProofSuiteReport] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaProofSuiteReport.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaProofSuiteReportLenses {
  const ZfaProofSuiteReportLenses();

  ZorphyLens<ZfaProofSuiteReport, List<String>> get flows =>
      const ZorphyLens<ZfaProofSuiteReport, List<String>>(
        path: ZfaProofSuiteReport.flowsPointer,
        get: _getFlows,
        set: _setFlows,
      );

  static List<String> _getFlows(ZfaProofSuiteReport root) => root.flows;

  static ZfaProofSuiteReport _setFlows(
    ZfaProofSuiteReport root,
    List<String> value,
  ) => root.copyWith(flows: value);

  ZorphyLens<ZfaProofSuiteReport, int> get totalMutants =>
      const ZorphyLens<ZfaProofSuiteReport, int>(
        path: ZfaProofSuiteReport.totalMutantsPointer,
        get: _getTotalMutants,
        set: _setTotalMutants,
      );

  static int _getTotalMutants(ZfaProofSuiteReport root) => root.totalMutants;

  static ZfaProofSuiteReport _setTotalMutants(
    ZfaProofSuiteReport root,
    int value,
  ) => root.copyWith(totalMutants: value);

  ZorphyLens<ZfaProofSuiteReport, List<String>> get survivingIds =>
      const ZorphyLens<ZfaProofSuiteReport, List<String>>(
        path: ZfaProofSuiteReport.survivingIdsPointer,
        get: _getSurvivingIds,
        set: _setSurvivingIds,
      );

  static List<String> _getSurvivingIds(ZfaProofSuiteReport root) =>
      root.survivingIds;

  static ZfaProofSuiteReport _setSurvivingIds(
    ZfaProofSuiteReport root,
    List<String> value,
  ) => root.copyWith(survivingIds: value);

  ZorphyLens<ZfaProofSuiteReport, List<String>> get emptyFlows =>
      const ZorphyLens<ZfaProofSuiteReport, List<String>>(
        path: ZfaProofSuiteReport.emptyFlowsPointer,
        get: _getEmptyFlows,
        set: _setEmptyFlows,
      );

  static List<String> _getEmptyFlows(ZfaProofSuiteReport root) =>
      root.emptyFlows;

  static ZfaProofSuiteReport _setEmptyFlows(
    ZfaProofSuiteReport root,
    List<String> value,
  ) => root.copyWith(emptyFlows: value);
}

/// Typed field descriptors over [ZfaProofSuiteReport] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaProofSuiteReportFields.all`.
abstract final class ZfaProofSuiteReportFields {
  static const ZorphyField<ZfaProofSuiteReport, List<String>> flows =
      ZorphyField<ZfaProofSuiteReport, List<String>>(
        name: 'flows',
        jsonKey: 'flows',
        pointer: ZfaProofSuiteReport.flowsPointer,
        get: _getFlows,
        set: _setFlows,
      );

  static const ZorphyField<ZfaProofSuiteReport, int> totalMutants =
      ZorphyField<ZfaProofSuiteReport, int>(
        name: 'totalMutants',
        jsonKey: 'totalMutants',
        pointer: ZfaProofSuiteReport.totalMutantsPointer,
        get: _getTotalMutants,
        set: _setTotalMutants,
      );

  static const ZorphyField<ZfaProofSuiteReport, List<String>> survivingIds =
      ZorphyField<ZfaProofSuiteReport, List<String>>(
        name: 'survivingIds',
        jsonKey: 'survivingIds',
        pointer: ZfaProofSuiteReport.survivingIdsPointer,
        get: _getSurvivingIds,
        set: _setSurvivingIds,
      );

  static const ZorphyField<ZfaProofSuiteReport, List<String>> emptyFlows =
      ZorphyField<ZfaProofSuiteReport, List<String>>(
        name: 'emptyFlows',
        jsonKey: 'emptyFlows',
        pointer: ZfaProofSuiteReport.emptyFlowsPointer,
        get: _getEmptyFlows,
        set: _setEmptyFlows,
      );

  static final List<ZorphyField<ZfaProofSuiteReport, Object?>> all =
      List.unmodifiable([
        flows.asObject,
        totalMutants.asObject,
        survivingIds.asObject,
        emptyFlows.asObject,
      ]);

  static List<String> _getFlows(ZfaProofSuiteReport root) => root.flows;

  static ZfaProofSuiteReport _setFlows(
    ZfaProofSuiteReport root,
    List<String> value,
  ) => root.copyWith(flows: value);

  static int _getTotalMutants(ZfaProofSuiteReport root) => root.totalMutants;

  static ZfaProofSuiteReport _setTotalMutants(
    ZfaProofSuiteReport root,
    int value,
  ) => root.copyWith(totalMutants: value);

  static List<String> _getSurvivingIds(ZfaProofSuiteReport root) =>
      root.survivingIds;

  static ZfaProofSuiteReport _setSurvivingIds(
    ZfaProofSuiteReport root,
    List<String> value,
  ) => root.copyWith(survivingIds: value);

  static List<String> _getEmptyFlows(ZfaProofSuiteReport root) =>
      root.emptyFlows;

  static ZfaProofSuiteReport _setEmptyFlows(
    ZfaProofSuiteReport root,
    List<String> value,
  ) => root.copyWith(emptyFlows: value);
}

/// The reflection-free value descriptor for [ZfaProofSuiteReport] (arrrrny/zorphy#1167).
final class _ZfaProofSuiteReportDescriptor
    implements ZorphyValueDescriptor<ZfaProofSuiteReport> {
  const _ZfaProofSuiteReportDescriptor._();

  static final List<ZorphyDescriptorField<ZfaProofSuiteReport, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaProofSuiteReport, Object?>(
      'flows',
      (entity) => entity.flows,
      (entity, value) => entity.copyWith(flows: value as List<String>),
    )),
    (ZorphyDescriptorField<ZfaProofSuiteReport, Object?>(
      'totalMutants',
      (entity) => entity.totalMutants,
      (entity, value) => entity.copyWith(totalMutants: value as int),
    )),
    (ZorphyDescriptorField<ZfaProofSuiteReport, Object?>(
      'survivingIds',
      (entity) => entity.survivingIds,
      (entity, value) => entity.copyWith(survivingIds: value as List<String>),
    )),
    (ZorphyDescriptorField<ZfaProofSuiteReport, Object?>(
      'emptyFlows',
      (entity) => entity.emptyFlows,
      (entity, value) => entity.copyWith(emptyFlows: value as List<String>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaProofSuiteReport.flowsPointer,
    ZfaProofSuiteReport.totalMutantsPointer,
    ZfaProofSuiteReport.survivingIdsPointer,
    ZfaProofSuiteReport.emptyFlowsPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaProofSuiteReport.flowsPointer,
    ZfaProofSuiteReport.totalMutantsPointer,
    ZfaProofSuiteReport.survivingIdsPointer,
    ZfaProofSuiteReport.emptyFlowsPointer,
  ];

  String get typeName {
    return 'ZfaProofSuiteReport';
  }

  List<ZorphyDescriptorField<ZfaProofSuiteReport, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaProofSuiteReport, Object?>(
        'flows',
        (entity) => entity.flows,
        (entity, value) => entity.copyWith(flows: value as List<String>),
      ),
      ZorphyDescriptorField<ZfaProofSuiteReport, Object?>(
        'totalMutants',
        (entity) => entity.totalMutants,
        (entity, value) => entity.copyWith(totalMutants: value as int),
      ),
      ZorphyDescriptorField<ZfaProofSuiteReport, Object?>(
        'survivingIds',
        (entity) => entity.survivingIds,
        (entity, value) => entity.copyWith(survivingIds: value as List<String>),
      ),
      ZorphyDescriptorField<ZfaProofSuiteReport, Object?>(
        'emptyFlows',
        (entity) => entity.emptyFlows,
        (entity, value) => entity.copyWith(emptyFlows: value as List<String>),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaProofSuiteReport entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaProofSuiteReport> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaProofSuiteReport.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaProofSuiteReport, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaProofSuiteReport, Object?>?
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
