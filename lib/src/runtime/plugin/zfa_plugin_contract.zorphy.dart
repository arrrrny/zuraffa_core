// dart format width=80
part of 'zfa_plugin_contract.dart';

// ignore_for_file: type=lint
final class ZfaPluginContract
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaPluginContract({
    this.pluginApiVersion = kZfaPluginApiVersion,
    this.protocol = 'json-rpc',
    this.transport = 'stdio',
    this.configKey = 'zfa.yaml',
    this.generatedFileSpecType = 'GeneratedFileSpec',
    this.capabilities = const <String>['json-rpc', 'stdio'],
  });

  ZfaPluginContract.fromTrusted({
    this.pluginApiVersion = kZfaPluginApiVersion,
    this.protocol = 'json-rpc',
    this.transport = 'stdio',
    this.configKey = 'zfa.yaml',
    this.generatedFileSpecType = 'GeneratedFileSpec',
    List<String> capabilities = const <String>['json-rpc', 'stdio'],
  }) : capabilities = List<String>.unmodifiable(capabilities);

  final int pluginApiVersion;

  final String protocol;

  final String transport;

  final String configKey;

  final String generatedFileSpecType;

  final List<String> capabilities;

  static const ZfaPluginContractLenses lenses = ZfaPluginContractLenses();

  static const ZorphyValueDescriptor<ZfaPluginContract> descriptor =
      _ZfaPluginContractDescriptor._();

  static const String pluginApiVersionPointer = '/pluginApiVersion';

  static const String protocolPointer = '/protocol';

  static const String transportPointer = '/transport';

  static const String configKeyPointer = '/configKey';

  static const String generatedFileSpecTypePointer = '/generatedFileSpecType';

  static const String capabilitiesPointer = '/capabilities';

  ZfaPluginContractCopyWith get copyWith => _ZfaPluginContractCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaPluginContract &&
        this.pluginApiVersion == other.pluginApiVersion &&
        this.protocol == other.protocol &&
        this.transport == other.transport &&
        this.configKey == other.configKey &&
        this.generatedFileSpecType == other.generatedFileSpecType &&
        ZorphyCollections.equals(this.capabilities, other.capabilities);
  }

  @override
  int get hashCode => Object.hashAll([
    pluginApiVersion,
    protocol,
    transport,
    configKey,
    generatedFileSpecType,
    ZorphyCollections.hash(capabilities),
  ]);

  @override
  String toString() =>
      'ZfaPluginContract(pluginApiVersion: ${pluginApiVersion}, protocol: ${protocol}, transport: ${transport}, configKey: ${configKey}, generatedFileSpecType: ${generatedFileSpecType}, capabilities: ${capabilities})';

  static ZorphyBoundaryResult<ZfaPluginContract> fromWire(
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
      return BoundaryErr<ZfaPluginContract>(
        targetType: 'ZfaPluginContract',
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
          'pluginApiVersion',
          'protocol',
          'transport',
          'configKey',
          'generatedFileSpecType',
          'capabilities',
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
    final Object? raw_pluginApiVersion = rawMap['pluginApiVersion'];
    int? _pluginApiVersion;
    if (rawMap.containsKey('pluginApiVersion')) {
      _pluginApiVersion = _boundaryAs<int>(
        raw_pluginApiVersion,
        pluginApiVersionPointer,
        violations,
      );
    }
    final Object? raw_protocol = rawMap['protocol'];
    String? _protocol;
    if (rawMap.containsKey('protocol')) {
      _protocol = _boundaryAs<String>(
        raw_protocol,
        protocolPointer,
        violations,
      );
    }
    final Object? raw_transport = rawMap['transport'];
    String? _transport;
    if (rawMap.containsKey('transport')) {
      _transport = _boundaryAs<String>(
        raw_transport,
        transportPointer,
        violations,
      );
    }
    final Object? raw_configKey = rawMap['configKey'];
    String? _configKey;
    if (rawMap.containsKey('configKey')) {
      _configKey = _boundaryAs<String>(
        raw_configKey,
        configKeyPointer,
        violations,
      );
    }
    final Object? raw_generatedFileSpecType = rawMap['generatedFileSpecType'];
    String? _generatedFileSpecType;
    if (rawMap.containsKey('generatedFileSpecType')) {
      _generatedFileSpecType = _boundaryAs<String>(
        raw_generatedFileSpecType,
        generatedFileSpecTypePointer,
        violations,
      );
    }
    final Object? raw_capabilities = rawMap['capabilities'];
    List<String>? _capabilities;
    if (rawMap.containsKey('capabilities')) {
      final list_capabilities = _boundaryList(
        raw_capabilities,
        capabilitiesPointer,
        violations,
      );
      if (list_capabilities != null) {
        final decoded_capabilities = <String>[];
        for (var i = 0; i < list_capabilities.length; i++) {
          final path_capabilities = capabilitiesPointer + '[$i]';
          final element_capabilities = _boundaryAs<String>(
            list_capabilities[i],
            path_capabilities,
            violations,
          );
          if (element_capabilities != null) {
            decoded_capabilities.add(element_capabilities);
          }
        }
        _capabilities = decoded_capabilities;
      }
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaPluginContract>(
        targetType: 'ZfaPluginContract',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaPluginContract>(
      ZfaPluginContract.fromTrusted(
        pluginApiVersion: rawMap.containsKey('pluginApiVersion')
            ? _pluginApiVersion!
            : _zorphyDefault_pluginApiVersion(),
        protocol: rawMap.containsKey('protocol')
            ? _protocol!
            : _zorphyDefault_protocol(),
        transport: rawMap.containsKey('transport')
            ? _transport!
            : _zorphyDefault_transport(),
        configKey: rawMap.containsKey('configKey')
            ? _configKey!
            : _zorphyDefault_configKey(),
        generatedFileSpecType: rawMap.containsKey('generatedFileSpecType')
            ? _generatedFileSpecType!
            : _zorphyDefault_generatedFileSpecType(),
        capabilities: rawMap.containsKey('capabilities')
            ? _capabilities!
            : _zorphyDefault_capabilities(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaPluginContract',
      );
    }
    final map = <String, Object?>{};
    map['pluginApiVersion'] = this.pluginApiVersion;
    map['protocol'] = this.protocol;
    map['transport'] = this.transport;
    map['configKey'] = this.configKey;
    map['generatedFileSpecType'] = this.generatedFileSpecType;
    map['capabilities'] = this.capabilities;
    return map;
  }

  static int _zorphyDefault_pluginApiVersion() {
    return kZfaPluginApiVersion;
  }

  static String _zorphyDefault_protocol() {
    return 'json-rpc';
  }

  static String _zorphyDefault_transport() {
    return 'stdio';
  }

  static String _zorphyDefault_configKey() {
    return 'zfa.yaml';
  }

  static String _zorphyDefault_generatedFileSpecType() {
    return 'GeneratedFileSpec';
  }

  static List<String> _zorphyDefault_capabilities() {
    return const <String>['json-rpc', 'stdio'];
  }

  static ZorphyBoundaryResult<ZfaPluginContract> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaPluginContract.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaPluginContract].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaPluginContract, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      pluginApiVersionPointer => ZorphyLens<ZfaPluginContract, Object?>(
        path: pluginApiVersionPointer,
        get: (root) => root.pluginApiVersion,
        set: (root, value) => root.copyWith(pluginApiVersion: value as int),
      ),
      protocolPointer => ZorphyLens<ZfaPluginContract, Object?>(
        path: protocolPointer,
        get: (root) => root.protocol,
        set: (root, value) => root.copyWith(protocol: value as String),
      ),
      transportPointer => ZorphyLens<ZfaPluginContract, Object?>(
        path: transportPointer,
        get: (root) => root.transport,
        set: (root, value) => root.copyWith(transport: value as String),
      ),
      configKeyPointer => ZorphyLens<ZfaPluginContract, Object?>(
        path: configKeyPointer,
        get: (root) => root.configKey,
        set: (root, value) => root.copyWith(configKey: value as String),
      ),
      generatedFileSpecTypePointer => ZorphyLens<ZfaPluginContract, Object?>(
        path: generatedFileSpecTypePointer,
        get: (root) => root.generatedFileSpecType,
        set: (root, value) =>
            root.copyWith(generatedFileSpecType: value as String),
      ),
      capabilitiesPointer => ZorphyLens<ZfaPluginContract, Object?>(
        path: capabilitiesPointer,
        get: (root) => root.capabilities,
        set: (root, value) =>
            root.copyWith(capabilities: value as List<String>),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaPluginContractCopyWith {
  ZfaPluginContract call({
    int? pluginApiVersion,
    String? protocol,
    String? transport,
    String? configKey,
    String? generatedFileSpecType,
    List<String>? capabilities,
  });
}

final class _ZfaPluginContractCopyWith implements ZfaPluginContractCopyWith {
  const _ZfaPluginContractCopyWith(this._value);

  final ZfaPluginContract _value;

  @override
  ZfaPluginContract call({
    Object? pluginApiVersion,
    Object? protocol,
    Object? transport,
    Object? configKey,
    Object? generatedFileSpecType,
    Object? capabilities,
  }) {
    _value;
    return ZfaPluginContract.fromTrusted(
      pluginApiVersion: pluginApiVersion == null
          ? _value.pluginApiVersion
          : pluginApiVersion as int,
      protocol: protocol == null ? _value.protocol : protocol as String,
      transport: transport == null ? _value.transport : transport as String,
      configKey: configKey == null ? _value.configKey : configKey as String,
      generatedFileSpecType: generatedFileSpecType == null
          ? _value.generatedFileSpecType
          : generatedFileSpecType as String,
      capabilities: capabilities == null
          ? _value.capabilities
          : capabilities as List<String>,
    );
  }
}

class ZfaPluginContractMockData {
  ZfaPluginContractMockData._();

  static ZfaPluginContract single({int seed = 0, int depth = 0}) {
    return ZfaPluginContract.fromTrusted(
      pluginApiVersion: seed % 97 + 369,
      protocol: 'protocol-${seed}',
      transport: 'transport-${seed}',
      configKey: 'configkey-${seed}',
      generatedFileSpecType: 'generatedfilespectype-${seed}',
      capabilities: ['capabilities-${seed}'],
    );
  }

  static ZfaPluginContract? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaPluginContract> list({int count = 10}) {
    return List<ZfaPluginContract>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaPluginContractWireFixtures {
  ZfaPluginContractWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaPluginContractMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(
      Map<String, Object?>.of(base)..['pluginApiVersion'] = 'not-an-int',
    );
    maps.add(Map<String, Object?>.of(base)..['protocol'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['transport'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['configKey'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['generatedFileSpecType'] = 12345);
    maps.add(Map<String, Object?>.of(base)..['capabilities'] = 'not-a-list');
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

/// Typed lenses over [ZfaPluginContract] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaPluginContract.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaPluginContractLenses {
  const ZfaPluginContractLenses();

  ZorphyLens<ZfaPluginContract, int> get pluginApiVersion =>
      const ZorphyLens<ZfaPluginContract, int>(
        path: ZfaPluginContract.pluginApiVersionPointer,
        get: _getPluginApiVersion,
        set: _setPluginApiVersion,
      );

  static int _getPluginApiVersion(ZfaPluginContract root) =>
      root.pluginApiVersion;

  static ZfaPluginContract _setPluginApiVersion(
    ZfaPluginContract root,
    int value,
  ) => root.copyWith(pluginApiVersion: value);

  ZorphyLens<ZfaPluginContract, String> get protocol =>
      const ZorphyLens<ZfaPluginContract, String>(
        path: ZfaPluginContract.protocolPointer,
        get: _getProtocol,
        set: _setProtocol,
      );

  static String _getProtocol(ZfaPluginContract root) => root.protocol;

  static ZfaPluginContract _setProtocol(ZfaPluginContract root, String value) =>
      root.copyWith(protocol: value);

  ZorphyLens<ZfaPluginContract, String> get transport =>
      const ZorphyLens<ZfaPluginContract, String>(
        path: ZfaPluginContract.transportPointer,
        get: _getTransport,
        set: _setTransport,
      );

  static String _getTransport(ZfaPluginContract root) => root.transport;

  static ZfaPluginContract _setTransport(
    ZfaPluginContract root,
    String value,
  ) => root.copyWith(transport: value);

  ZorphyLens<ZfaPluginContract, String> get configKey =>
      const ZorphyLens<ZfaPluginContract, String>(
        path: ZfaPluginContract.configKeyPointer,
        get: _getConfigKey,
        set: _setConfigKey,
      );

  static String _getConfigKey(ZfaPluginContract root) => root.configKey;

  static ZfaPluginContract _setConfigKey(
    ZfaPluginContract root,
    String value,
  ) => root.copyWith(configKey: value);

  ZorphyLens<ZfaPluginContract, String> get generatedFileSpecType =>
      const ZorphyLens<ZfaPluginContract, String>(
        path: ZfaPluginContract.generatedFileSpecTypePointer,
        get: _getGeneratedFileSpecType,
        set: _setGeneratedFileSpecType,
      );

  static String _getGeneratedFileSpecType(ZfaPluginContract root) =>
      root.generatedFileSpecType;

  static ZfaPluginContract _setGeneratedFileSpecType(
    ZfaPluginContract root,
    String value,
  ) => root.copyWith(generatedFileSpecType: value);

  ZorphyLens<ZfaPluginContract, List<String>> get capabilities =>
      const ZorphyLens<ZfaPluginContract, List<String>>(
        path: ZfaPluginContract.capabilitiesPointer,
        get: _getCapabilities,
        set: _setCapabilities,
      );

  static List<String> _getCapabilities(ZfaPluginContract root) =>
      root.capabilities;

  static ZfaPluginContract _setCapabilities(
    ZfaPluginContract root,
    List<String> value,
  ) => root.copyWith(capabilities: value);
}

/// Typed field descriptors over [ZfaPluginContract] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaPluginContractFields.all`.
abstract final class ZfaPluginContractFields {
  static const ZorphyField<ZfaPluginContract, int> pluginApiVersion =
      ZorphyField<ZfaPluginContract, int>(
        name: 'pluginApiVersion',
        jsonKey: 'pluginApiVersion',
        pointer: ZfaPluginContract.pluginApiVersionPointer,
        get: _getPluginApiVersion,
        set: _setPluginApiVersion,
      );

  static const ZorphyField<ZfaPluginContract, String> protocol =
      ZorphyField<ZfaPluginContract, String>(
        name: 'protocol',
        jsonKey: 'protocol',
        pointer: ZfaPluginContract.protocolPointer,
        get: _getProtocol,
        set: _setProtocol,
      );

  static const ZorphyField<ZfaPluginContract, String> transport =
      ZorphyField<ZfaPluginContract, String>(
        name: 'transport',
        jsonKey: 'transport',
        pointer: ZfaPluginContract.transportPointer,
        get: _getTransport,
        set: _setTransport,
      );

  static const ZorphyField<ZfaPluginContract, String> configKey =
      ZorphyField<ZfaPluginContract, String>(
        name: 'configKey',
        jsonKey: 'configKey',
        pointer: ZfaPluginContract.configKeyPointer,
        get: _getConfigKey,
        set: _setConfigKey,
      );

  static const ZorphyField<ZfaPluginContract, String> generatedFileSpecType =
      ZorphyField<ZfaPluginContract, String>(
        name: 'generatedFileSpecType',
        jsonKey: 'generatedFileSpecType',
        pointer: ZfaPluginContract.generatedFileSpecTypePointer,
        get: _getGeneratedFileSpecType,
        set: _setGeneratedFileSpecType,
      );

  static const ZorphyField<ZfaPluginContract, List<String>> capabilities =
      ZorphyField<ZfaPluginContract, List<String>>(
        name: 'capabilities',
        jsonKey: 'capabilities',
        pointer: ZfaPluginContract.capabilitiesPointer,
        get: _getCapabilities,
        set: _setCapabilities,
      );

  static final List<ZorphyField<ZfaPluginContract, Object?>> all =
      List.unmodifiable([
        pluginApiVersion.asObject,
        protocol.asObject,
        transport.asObject,
        configKey.asObject,
        generatedFileSpecType.asObject,
        capabilities.asObject,
      ]);

  static int _getPluginApiVersion(ZfaPluginContract root) =>
      root.pluginApiVersion;

  static ZfaPluginContract _setPluginApiVersion(
    ZfaPluginContract root,
    int value,
  ) => root.copyWith(pluginApiVersion: value);

  static String _getProtocol(ZfaPluginContract root) => root.protocol;

  static ZfaPluginContract _setProtocol(ZfaPluginContract root, String value) =>
      root.copyWith(protocol: value);

  static String _getTransport(ZfaPluginContract root) => root.transport;

  static ZfaPluginContract _setTransport(
    ZfaPluginContract root,
    String value,
  ) => root.copyWith(transport: value);

  static String _getConfigKey(ZfaPluginContract root) => root.configKey;

  static ZfaPluginContract _setConfigKey(
    ZfaPluginContract root,
    String value,
  ) => root.copyWith(configKey: value);

  static String _getGeneratedFileSpecType(ZfaPluginContract root) =>
      root.generatedFileSpecType;

  static ZfaPluginContract _setGeneratedFileSpecType(
    ZfaPluginContract root,
    String value,
  ) => root.copyWith(generatedFileSpecType: value);

  static List<String> _getCapabilities(ZfaPluginContract root) =>
      root.capabilities;

  static ZfaPluginContract _setCapabilities(
    ZfaPluginContract root,
    List<String> value,
  ) => root.copyWith(capabilities: value);
}

/// The reflection-free value descriptor for [ZfaPluginContract] (arrrrny/zorphy#1167).
final class _ZfaPluginContractDescriptor
    implements ZorphyValueDescriptor<ZfaPluginContract> {
  const _ZfaPluginContractDescriptor._();

  static final List<ZorphyDescriptorField<ZfaPluginContract, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaPluginContract, Object?>(
      'pluginApiVersion',
      (entity) => entity.pluginApiVersion,
      (entity, value) => entity.copyWith(pluginApiVersion: value as int),
    )),
    (ZorphyDescriptorField<ZfaPluginContract, Object?>(
      'protocol',
      (entity) => entity.protocol,
      (entity, value) => entity.copyWith(protocol: value as String),
    )),
    (ZorphyDescriptorField<ZfaPluginContract, Object?>(
      'transport',
      (entity) => entity.transport,
      (entity, value) => entity.copyWith(transport: value as String),
    )),
    (ZorphyDescriptorField<ZfaPluginContract, Object?>(
      'configKey',
      (entity) => entity.configKey,
      (entity, value) => entity.copyWith(configKey: value as String),
    )),
    (ZorphyDescriptorField<ZfaPluginContract, Object?>(
      'generatedFileSpecType',
      (entity) => entity.generatedFileSpecType,
      (entity, value) =>
          entity.copyWith(generatedFileSpecType: value as String),
    )),
    (ZorphyDescriptorField<ZfaPluginContract, Object?>(
      'capabilities',
      (entity) => entity.capabilities,
      (entity, value) => entity.copyWith(capabilities: value as List<String>),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaPluginContract.pluginApiVersionPointer,
    ZfaPluginContract.protocolPointer,
    ZfaPluginContract.transportPointer,
    ZfaPluginContract.configKeyPointer,
    ZfaPluginContract.generatedFileSpecTypePointer,
    ZfaPluginContract.capabilitiesPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaPluginContract.pluginApiVersionPointer,
    ZfaPluginContract.protocolPointer,
    ZfaPluginContract.transportPointer,
    ZfaPluginContract.configKeyPointer,
    ZfaPluginContract.generatedFileSpecTypePointer,
    ZfaPluginContract.capabilitiesPointer,
  ];

  String get typeName {
    return 'ZfaPluginContract';
  }

  List<ZorphyDescriptorField<ZfaPluginContract, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaPluginContract, Object?>(
        'pluginApiVersion',
        (entity) => entity.pluginApiVersion,
        (entity, value) => entity.copyWith(pluginApiVersion: value as int),
      ),
      ZorphyDescriptorField<ZfaPluginContract, Object?>(
        'protocol',
        (entity) => entity.protocol,
        (entity, value) => entity.copyWith(protocol: value as String),
      ),
      ZorphyDescriptorField<ZfaPluginContract, Object?>(
        'transport',
        (entity) => entity.transport,
        (entity, value) => entity.copyWith(transport: value as String),
      ),
      ZorphyDescriptorField<ZfaPluginContract, Object?>(
        'configKey',
        (entity) => entity.configKey,
        (entity, value) => entity.copyWith(configKey: value as String),
      ),
      ZorphyDescriptorField<ZfaPluginContract, Object?>(
        'generatedFileSpecType',
        (entity) => entity.generatedFileSpecType,
        (entity, value) =>
            entity.copyWith(generatedFileSpecType: value as String),
      ),
      ZorphyDescriptorField<ZfaPluginContract, Object?>(
        'capabilities',
        (entity) => entity.capabilities,
        (entity, value) => entity.copyWith(capabilities: value as List<String>),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaPluginContract entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaPluginContract> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaPluginContract.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaPluginContract, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaPluginContract, Object?>?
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
