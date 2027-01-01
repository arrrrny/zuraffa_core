// dart format width=80
part of 'cache_policy.dart';

// ignore_for_file: type=lint
final class _ZorphyCopyWithSentinel {
  const _ZorphyCopyWithSentinel();
}

const Object _sentinel = _ZorphyCopyWithSentinel();
bool _zorphyCopyWithIdentical(Object? a, Object? b) {
  return identical(a, b);
}

sealed class CachePolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const CachePolicy();

  const factory CachePolicy.noCache() = NoCachePolicy.fromTrusted;

  const factory CachePolicy.cacheFirst({Duration? ttl}) =
      CacheFirstPolicy.fromTrusted;

  const factory CachePolicy.networkFirst({Duration? ttl}) =
      NetworkFirstPolicy.fromTrusted;

  const factory CachePolicy.staleWhileRevalidate({required Duration maxAge}) =
      StaleWhileRevalidatePolicy.fromTrusted;

  static const ZorphyValueDescriptor<CachePolicy> descriptor =
      _CachePolicyDescriptor._();

  static const String ttlPointer = '/ttl';

  static const String maxAgePointer = '/maxAge';

  static ZorphyBoundaryResult<CachePolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final Object? tag = raw['kind'];
    if (tag is String) {
      switch (tag) {
        case 'no_cache_policy':
          return NoCachePolicy.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<CachePolicy>>(
            (value) => BoundaryOk<CachePolicy>(value),
            (error) => BoundaryErr<CachePolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'cache_first_policy':
          return CacheFirstPolicy.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<CachePolicy>>(
            (value) => BoundaryOk<CachePolicy>(value),
            (error) => BoundaryErr<CachePolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'network_first_policy':
          return NetworkFirstPolicy.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<CachePolicy>>(
            (value) => BoundaryOk<CachePolicy>(value),
            (error) => BoundaryErr<CachePolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
        case 'stale_while_revalidate_policy':
          return StaleWhileRevalidatePolicy.fromWire(
            raw,
            mode: mode,
            depth: depth,
            maxDepth: maxDepth,
          ).fold<ZorphyBoundaryResult<CachePolicy>>(
            (value) => BoundaryOk<CachePolicy>(value),
            (error) => BoundaryErr<CachePolicy>(
              targetType: error.targetType,
              violations: error.violations,
            ),
          );
      }
    }
    return BoundaryErr<CachePolicy>(
      targetType: 'CachePolicy',
      violations: <FieldViolation>[
        FieldViolation(
          path: '/kind',
          expected: 'String (one of: no_cache_policy, cache_first_policy, network_first_policy, stale_while_revalidate_policy)',
          actual: _boundaryDescribe(tag),
        ),
      ],
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64});
  static ZorphyBoundaryResult<CachePolicy> fromJson(Map<String, dynamic> json) {
    return CachePolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CachePolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CachePolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      ttlPointer => ZorphyLens<CachePolicy, Object?>(
        path: ttlPointer,
        get: (root) => switch (root) {
          CacheFirstPolicy _node => _node.ttl,
          NetworkFirstPolicy _node => _node.ttl,
          _ => null,
        },
        set: (root, value) => switch (root) {
          CacheFirstPolicy _node => _node.copyWith(ttl: value as Duration?),
          NetworkFirstPolicy _node => _node.copyWith(ttl: value as Duration?),
          _ => root,
        },
      ),
      maxAgePointer => ZorphyLens<CachePolicy, Object?>(
        path: maxAgePointer,
        get: (root) => switch (root) {
          StaleWhileRevalidatePolicy _node => _node.maxAge,
          _ => null,
        },
        set: (root, value) => switch (root) {
          StaleWhileRevalidatePolicy _node => _node.copyWith(
            maxAge: value as Duration,
          ),
          _ => root,
        },
      ),
      _ => null,
    };
  }
}

final class NoCachePolicy extends CachePolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  const NoCachePolicy.fromTrusted();

  const NoCachePolicy();

  static const ZorphyValueDescriptor<NoCachePolicy> descriptor =
      _NoCachePolicyDescriptor._();

  NoCachePolicyCopyWith get copyWith => _NoCachePolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NoCachePolicy;
  }

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'NoCachePolicy';

  static ZorphyBoundaryResult<NoCachePolicy> fromWire(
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
      return BoundaryErr<NoCachePolicy>(
        targetType: 'NoCachePolicy',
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
        if (!<String>{'kind'}.contains(key)) {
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
    if (violations.isNotEmpty) {
      return BoundaryErr<NoCachePolicy>(
        targetType: 'NoCachePolicy',
        violations: violations,
      );
    }
    return BoundaryOk<NoCachePolicy>(NoCachePolicy.fromTrusted());
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding NoCachePolicy',
      );
    }
    final map = <String, Object?>{'kind': 'no_cache_policy'};
    return map;
  }

  static ZorphyBoundaryResult<NoCachePolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return NoCachePolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [NoCachePolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<NoCachePolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      _ => null,
    };
  }
}

abstract interface class NoCachePolicyCopyWith {
  NoCachePolicy call();
}

final class _NoCachePolicyCopyWith implements NoCachePolicyCopyWith {
  const _NoCachePolicyCopyWith(this._value);

  final NoCachePolicy _value;

  @override
  NoCachePolicy call() {
    _value;
    return NoCachePolicy.fromTrusted();
  }
}

final class CacheFirstPolicy extends CachePolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const CacheFirstPolicy({this.ttl});

  const CacheFirstPolicy.fromTrusted({this.ttl});

  final Duration? ttl;

  static const CacheFirstPolicyLenses lenses = CacheFirstPolicyLenses();

  static const ZorphyValueDescriptor<CacheFirstPolicy> descriptor =
      _CacheFirstPolicyDescriptor._();

  static const String ttlPointer = '/ttl';

  CacheFirstPolicyCopyWith get copyWith => _CacheFirstPolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CacheFirstPolicy && this.ttl == other.ttl;
  }

  @override
  int get hashCode => Object.hashAll([ttl]);

  @override
  String toString() => 'CacheFirstPolicy(ttl: ${ttl})';

  static ZorphyBoundaryResult<CacheFirstPolicy> fromWire(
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
      return BoundaryErr<CacheFirstPolicy>(
        targetType: 'CacheFirstPolicy',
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
        if (!<String>{'ttl', 'kind'}.contains(key)) {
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
    final Object? raw_ttl = rawMap['ttl'];
    Duration? _ttl;
    if (raw_ttl != null) {
      _ttl = ZorphyPatchWire.asDuration(raw_ttl, ttlPointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<CacheFirstPolicy>(
        targetType: 'CacheFirstPolicy',
        violations: violations,
      );
    }
    return BoundaryOk<CacheFirstPolicy>(
      CacheFirstPolicy.fromTrusted(ttl: _ttl),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding CacheFirstPolicy',
      );
    }
    final map = <String, Object?>{'kind': 'cache_first_policy'};
    final _ttl = this.ttl;
    if (_ttl != null) {
      map['ttl'] = _ttl.inMicroseconds;
    }
    return map;
  }

  static ZorphyBoundaryResult<CacheFirstPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return CacheFirstPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [CacheFirstPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<CacheFirstPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      ttlPointer => ZorphyLens<CacheFirstPolicy, Object?>(
        path: ttlPointer,
        get: (root) => root.ttl,
        set: (root, value) => root.copyWith(ttl: value as Duration?),
      ),
      _ => null,
    };
  }
}

abstract interface class CacheFirstPolicyCopyWith {
  CacheFirstPolicy call({Object? ttl = _sentinel});
}

final class _CacheFirstPolicyCopyWith implements CacheFirstPolicyCopyWith {
  const _CacheFirstPolicyCopyWith(this._value);

  final CacheFirstPolicy _value;

  @override
  CacheFirstPolicy call({Object? ttl = _sentinel}) {
    _value;
    return CacheFirstPolicy.fromTrusted(
      ttl: _zorphyCopyWithIdentical(ttl, _sentinel)
          ? _value.ttl
          : ttl as Duration?,
    );
  }
}

final class NetworkFirstPolicy extends CachePolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const NetworkFirstPolicy({this.ttl});

  const NetworkFirstPolicy.fromTrusted({this.ttl});

  final Duration? ttl;

  static const NetworkFirstPolicyLenses lenses = NetworkFirstPolicyLenses();

  static const ZorphyValueDescriptor<NetworkFirstPolicy> descriptor =
      _NetworkFirstPolicyDescriptor._();

  static const String ttlPointer = '/ttl';

  NetworkFirstPolicyCopyWith get copyWith => _NetworkFirstPolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NetworkFirstPolicy && this.ttl == other.ttl;
  }

  @override
  int get hashCode => Object.hashAll([ttl]);

  @override
  String toString() => 'NetworkFirstPolicy(ttl: ${ttl})';

  static ZorphyBoundaryResult<NetworkFirstPolicy> fromWire(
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
      return BoundaryErr<NetworkFirstPolicy>(
        targetType: 'NetworkFirstPolicy',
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
        if (!<String>{'ttl', 'kind'}.contains(key)) {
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
    final Object? raw_ttl = rawMap['ttl'];
    Duration? _ttl;
    if (raw_ttl != null) {
      _ttl = ZorphyPatchWire.asDuration(raw_ttl, ttlPointer, violations);
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<NetworkFirstPolicy>(
        targetType: 'NetworkFirstPolicy',
        violations: violations,
      );
    }
    return BoundaryOk<NetworkFirstPolicy>(
      NetworkFirstPolicy.fromTrusted(ttl: _ttl),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding NetworkFirstPolicy',
      );
    }
    final map = <String, Object?>{'kind': 'network_first_policy'};
    final _ttl = this.ttl;
    if (_ttl != null) {
      map['ttl'] = _ttl.inMicroseconds;
    }
    return map;
  }

  static ZorphyBoundaryResult<NetworkFirstPolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return NetworkFirstPolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [NetworkFirstPolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<NetworkFirstPolicy, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      ttlPointer => ZorphyLens<NetworkFirstPolicy, Object?>(
        path: ttlPointer,
        get: (root) => root.ttl,
        set: (root, value) => root.copyWith(ttl: value as Duration?),
      ),
      _ => null,
    };
  }
}

abstract interface class NetworkFirstPolicyCopyWith {
  NetworkFirstPolicy call({Object? ttl = _sentinel});
}

final class _NetworkFirstPolicyCopyWith implements NetworkFirstPolicyCopyWith {
  const _NetworkFirstPolicyCopyWith(this._value);

  final NetworkFirstPolicy _value;

  @override
  NetworkFirstPolicy call({Object? ttl = _sentinel}) {
    _value;
    return NetworkFirstPolicy.fromTrusted(
      ttl: _zorphyCopyWithIdentical(ttl, _sentinel)
          ? _value.ttl
          : ttl as Duration?,
    );
  }
}

final class StaleWhileRevalidatePolicy extends CachePolicy
    implements ZorphyUnionBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const StaleWhileRevalidatePolicy({required this.maxAge});

  const StaleWhileRevalidatePolicy.fromTrusted({required this.maxAge});

  final Duration maxAge;

  static const StaleWhileRevalidatePolicyLenses lenses =
      StaleWhileRevalidatePolicyLenses();

  static const ZorphyValueDescriptor<StaleWhileRevalidatePolicy> descriptor =
      _StaleWhileRevalidatePolicyDescriptor._();

  static const String maxAgePointer = '/maxAge';

  StaleWhileRevalidatePolicyCopyWith get copyWith =>
      _StaleWhileRevalidatePolicyCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StaleWhileRevalidatePolicy && this.maxAge == other.maxAge;
  }

  @override
  int get hashCode => Object.hashAll([maxAge]);

  @override
  String toString() => 'StaleWhileRevalidatePolicy(maxAge: ${maxAge})';

  static ZorphyBoundaryResult<StaleWhileRevalidatePolicy> fromWire(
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
      return BoundaryErr<StaleWhileRevalidatePolicy>(
        targetType: 'StaleWhileRevalidatePolicy',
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
        if (!<String>{'maxAge', 'kind'}.contains(key)) {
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
    final Object? raw_maxAge = rawMap['maxAge'];
    final Duration? _maxAge = ZorphyPatchWire.asDuration(
      raw_maxAge,
      maxAgePointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<StaleWhileRevalidatePolicy>(
        targetType: 'StaleWhileRevalidatePolicy',
        violations: violations,
      );
    }
    return BoundaryOk<StaleWhileRevalidatePolicy>(
      StaleWhileRevalidatePolicy.fromTrusted(maxAge: _maxAge!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding StaleWhileRevalidatePolicy',
      );
    }
    final map = <String, Object?>{'kind': 'stale_while_revalidate_policy'};
    map['maxAge'] = this.maxAge.inMicroseconds;
    return map;
  }

  static ZorphyBoundaryResult<StaleWhileRevalidatePolicy> fromJson(
    Map<String, dynamic> json,
  ) {
    return StaleWhileRevalidatePolicy.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [StaleWhileRevalidatePolicy].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<StaleWhileRevalidatePolicy, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      maxAgePointer => ZorphyLens<StaleWhileRevalidatePolicy, Object?>(
        path: maxAgePointer,
        get: (root) => root.maxAge,
        set: (root, value) => root.copyWith(maxAge: value as Duration),
      ),
      _ => null,
    };
  }
}

abstract interface class StaleWhileRevalidatePolicyCopyWith {
  StaleWhileRevalidatePolicy call({Duration? maxAge});
}

final class _StaleWhileRevalidatePolicyCopyWith
    implements StaleWhileRevalidatePolicyCopyWith {
  const _StaleWhileRevalidatePolicyCopyWith(this._value);

  final StaleWhileRevalidatePolicy _value;

  @override
  StaleWhileRevalidatePolicy call({Object? maxAge}) {
    _value;
    return StaleWhileRevalidatePolicy.fromTrusted(
      maxAge: maxAge == null ? _value.maxAge : maxAge as Duration,
    );
  }
}

class CachePolicyMockData {
  CachePolicyMockData._();

  static CachePolicy single({int seed = 0, int depth = 0}) {
    return switch (seed % 4) {
      0 => NoCachePolicyMockData.single(seed: seed, depth: depth),
      1 => CacheFirstPolicyMockData.single(seed: seed, depth: depth),
      2 => NetworkFirstPolicyMockData.single(seed: seed, depth: depth),
      3 => StaleWhileRevalidatePolicyMockData.single(seed: seed, depth: depth),
      _ => throw StateError('seed outside the rotation'),
    };
  }

  static CachePolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CachePolicy> list({int count = 10}) {
    return List<CachePolicy>.generate(count, (index) => single(seed: index));
  }
}

class CachePolicyWireFixtures {
  CachePolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CachePolicyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(
      Map<String, Object?>.of(base)..remove('kind'),
    ); // missing discriminator
    maps.add(
      Map<String, Object?>.of(base)..['kind'] = '__unknown_discriminator__',
    ); // unknown discriminator
    final base3 = validMap(seed: 3);
    maps.add(Map<String, Object?>.of(base3)..remove('maxAge'));
    return maps;
  }
}

class NoCachePolicyMockData {
  NoCachePolicyMockData._();

  static NoCachePolicy single({int seed = 0, int depth = 0}) {
    return const NoCachePolicy();
  }

  static NoCachePolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<NoCachePolicy> list({int count = 10}) {
    return List<NoCachePolicy>.generate(count, (index) => single(seed: index));
  }
}

class NoCachePolicyWireFixtures {
  NoCachePolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return NoCachePolicyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final maps = <Map<String, Object?>>[];
    return maps;
  }
}

class CacheFirstPolicyMockData {
  CacheFirstPolicyMockData._();

  static CacheFirstPolicy single({int seed = 0, int depth = 0}) {
    return CacheFirstPolicy.fromTrusted(ttl: Duration(hours: seed + 180));
  }

  static CacheFirstPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<CacheFirstPolicy> list({int count = 10}) {
    return List<CacheFirstPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class CacheFirstPolicyWireFixtures {
  CacheFirstPolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return CacheFirstPolicyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final maps = <Map<String, Object?>>[];
    return maps;
  }
}

class NetworkFirstPolicyMockData {
  NetworkFirstPolicyMockData._();

  static NetworkFirstPolicy single({int seed = 0, int depth = 0}) {
    return NetworkFirstPolicy.fromTrusted(ttl: Duration(hours: seed + 180));
  }

  static NetworkFirstPolicy? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<NetworkFirstPolicy> list({int count = 10}) {
    return List<NetworkFirstPolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class NetworkFirstPolicyWireFixtures {
  NetworkFirstPolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return NetworkFirstPolicyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final maps = <Map<String, Object?>>[];
    return maps;
  }
}

class StaleWhileRevalidatePolicyMockData {
  StaleWhileRevalidatePolicyMockData._();

  static StaleWhileRevalidatePolicy single({int seed = 0, int depth = 0}) {
    return StaleWhileRevalidatePolicy.fromTrusted(
      maxAge: Duration(hours: seed + 675),
    );
  }

  static StaleWhileRevalidatePolicy? maybeSingle({
    int seed = 0,
    int depth = 0,
  }) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<StaleWhileRevalidatePolicy> list({int count = 10}) {
    return List<StaleWhileRevalidatePolicy>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class StaleWhileRevalidatePolicyWireFixtures {
  StaleWhileRevalidatePolicyWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return StaleWhileRevalidatePolicyMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('maxAge'));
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

/// Typed lenses over [CacheFirstPolicy] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `CacheFirstPolicy.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class CacheFirstPolicyLenses {
  const CacheFirstPolicyLenses();

  ZorphyLens<CacheFirstPolicy, Duration?> get ttl =>
      const ZorphyLens<CacheFirstPolicy, Duration?>(
        path: CacheFirstPolicy.ttlPointer,
        get: _getTtl,
        set: _setTtl,
      );

  static Duration? _getTtl(CacheFirstPolicy root) => root.ttl;

  static CacheFirstPolicy _setTtl(CacheFirstPolicy root, Duration? value) =>
      root.copyWith(ttl: value);
}

/// Typed lenses over [NetworkFirstPolicy] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `NetworkFirstPolicy.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class NetworkFirstPolicyLenses {
  const NetworkFirstPolicyLenses();

  ZorphyLens<NetworkFirstPolicy, Duration?> get ttl =>
      const ZorphyLens<NetworkFirstPolicy, Duration?>(
        path: NetworkFirstPolicy.ttlPointer,
        get: _getTtl,
        set: _setTtl,
      );

  static Duration? _getTtl(NetworkFirstPolicy root) => root.ttl;

  static NetworkFirstPolicy _setTtl(NetworkFirstPolicy root, Duration? value) =>
      root.copyWith(ttl: value);
}

/// Typed lenses over [StaleWhileRevalidatePolicy] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `StaleWhileRevalidatePolicy.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class StaleWhileRevalidatePolicyLenses {
  const StaleWhileRevalidatePolicyLenses();

  ZorphyLens<StaleWhileRevalidatePolicy, Duration> get maxAge =>
      const ZorphyLens<StaleWhileRevalidatePolicy, Duration>(
        path: StaleWhileRevalidatePolicy.maxAgePointer,
        get: _getMaxAge,
        set: _setMaxAge,
      );

  static Duration _getMaxAge(StaleWhileRevalidatePolicy root) => root.maxAge;

  static StaleWhileRevalidatePolicy _setMaxAge(
    StaleWhileRevalidatePolicy root,
    Duration value,
  ) => root.copyWith(maxAge: value);
}

/// Typed field descriptors over [CacheFirstPolicy] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `CacheFirstPolicyFields.all`.
abstract final class CacheFirstPolicyFields {
  static const ZorphyField<CacheFirstPolicy, Duration?> ttl =
      ZorphyField<CacheFirstPolicy, Duration?>(
        name: 'ttl',
        jsonKey: 'ttl',
        pointer: CacheFirstPolicy.ttlPointer,
        get: _getTtl,
        set: _setTtl,
      );

  static final List<ZorphyField<CacheFirstPolicy, Object?>> all =
      List.unmodifiable([ttl.asObject]);

  static Duration? _getTtl(CacheFirstPolicy root) => root.ttl;

  static CacheFirstPolicy _setTtl(CacheFirstPolicy root, Duration? value) =>
      root.copyWith(ttl: value);
}

/// Typed field descriptors over [NetworkFirstPolicy] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `NetworkFirstPolicyFields.all`.
abstract final class NetworkFirstPolicyFields {
  static const ZorphyField<NetworkFirstPolicy, Duration?> ttl =
      ZorphyField<NetworkFirstPolicy, Duration?>(
        name: 'ttl',
        jsonKey: 'ttl',
        pointer: NetworkFirstPolicy.ttlPointer,
        get: _getTtl,
        set: _setTtl,
      );

  static final List<ZorphyField<NetworkFirstPolicy, Object?>> all =
      List.unmodifiable([ttl.asObject]);

  static Duration? _getTtl(NetworkFirstPolicy root) => root.ttl;

  static NetworkFirstPolicy _setTtl(NetworkFirstPolicy root, Duration? value) =>
      root.copyWith(ttl: value);
}

/// Typed field descriptors over [StaleWhileRevalidatePolicy] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `StaleWhileRevalidatePolicyFields.all`.
abstract final class StaleWhileRevalidatePolicyFields {
  static const ZorphyField<StaleWhileRevalidatePolicy, Duration> maxAge =
      ZorphyField<StaleWhileRevalidatePolicy, Duration>(
        name: 'maxAge',
        jsonKey: 'maxAge',
        pointer: StaleWhileRevalidatePolicy.maxAgePointer,
        get: _getMaxAge,
        set: _setMaxAge,
      );

  static final List<ZorphyField<StaleWhileRevalidatePolicy, Object?>> all =
      List.unmodifiable([maxAge.asObject]);

  static Duration _getMaxAge(StaleWhileRevalidatePolicy root) => root.maxAge;

  static StaleWhileRevalidatePolicy _setMaxAge(
    StaleWhileRevalidatePolicy root,
    Duration value,
  ) => root.copyWith(maxAge: value);
}

/// The reflection-free value descriptor for [NoCachePolicy] (arrrrny/zorphy#1167).
final class _NoCachePolicyDescriptor
    implements ZorphyValueDescriptor<NoCachePolicy> {
  const _NoCachePolicyDescriptor._();

  static final List<ZorphyDescriptorField<NoCachePolicy, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'NoCachePolicy';
  }

  List<ZorphyDescriptorField<NoCachePolicy, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(NoCachePolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<NoCachePolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return NoCachePolicy.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<NoCachePolicy, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<NoCachePolicy, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [CacheFirstPolicy] (arrrrny/zorphy#1167).
final class _CacheFirstPolicyDescriptor
    implements ZorphyValueDescriptor<CacheFirstPolicy> {
  const _CacheFirstPolicyDescriptor._();

  static final List<ZorphyDescriptorField<CacheFirstPolicy, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<CacheFirstPolicy, Object?>(
      'ttl',
      (entity) => entity.ttl,
      (entity, value) => entity.copyWith(ttl: value as Duration?),
    )),
  ];

  static final List<String> _descriptorPointers = [CacheFirstPolicy.ttlPointer];

  static final List<String> _descriptorWirePointers = [
    CacheFirstPolicy.ttlPointer,
  ];

  String get typeName {
    return 'CacheFirstPolicy';
  }

  List<ZorphyDescriptorField<CacheFirstPolicy, Object?>> get fields {
    return [
      ZorphyDescriptorField<CacheFirstPolicy, Object?>(
        'ttl',
        (entity) => entity.ttl,
        (entity, value) => entity.copyWith(ttl: value as Duration?),
      ),
    ];
  }

  Map<String, Object?> toWire(CacheFirstPolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CacheFirstPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CacheFirstPolicy.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CacheFirstPolicy, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CacheFirstPolicy, Object?>? _descriptorByPointer(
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

/// The reflection-free value descriptor for [NetworkFirstPolicy] (arrrrny/zorphy#1167).
final class _NetworkFirstPolicyDescriptor
    implements ZorphyValueDescriptor<NetworkFirstPolicy> {
  const _NetworkFirstPolicyDescriptor._();

  static final List<ZorphyDescriptorField<NetworkFirstPolicy, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<NetworkFirstPolicy, Object?>(
      'ttl',
      (entity) => entity.ttl,
      (entity, value) => entity.copyWith(ttl: value as Duration?),
    )),
  ];

  static final List<String> _descriptorPointers = [
    NetworkFirstPolicy.ttlPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    NetworkFirstPolicy.ttlPointer,
  ];

  String get typeName {
    return 'NetworkFirstPolicy';
  }

  List<ZorphyDescriptorField<NetworkFirstPolicy, Object?>> get fields {
    return [
      ZorphyDescriptorField<NetworkFirstPolicy, Object?>(
        'ttl',
        (entity) => entity.ttl,
        (entity, value) => entity.copyWith(ttl: value as Duration?),
      ),
    ];
  }

  Map<String, Object?> toWire(NetworkFirstPolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<NetworkFirstPolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return NetworkFirstPolicy.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<NetworkFirstPolicy, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<NetworkFirstPolicy, Object?>?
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

/// The reflection-free value descriptor for [StaleWhileRevalidatePolicy] (arrrrny/zorphy#1167).
final class _StaleWhileRevalidatePolicyDescriptor
    implements ZorphyValueDescriptor<StaleWhileRevalidatePolicy> {
  const _StaleWhileRevalidatePolicyDescriptor._();

  static final List<ZorphyDescriptorField<StaleWhileRevalidatePolicy, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<StaleWhileRevalidatePolicy, Object?>(
      'maxAge',
      (entity) => entity.maxAge,
      (entity, value) => entity.copyWith(maxAge: value as Duration),
    )),
  ];

  static final List<String> _descriptorPointers = [
    StaleWhileRevalidatePolicy.maxAgePointer,
  ];

  static final List<String> _descriptorWirePointers = [
    StaleWhileRevalidatePolicy.maxAgePointer,
  ];

  String get typeName {
    return 'StaleWhileRevalidatePolicy';
  }

  List<ZorphyDescriptorField<StaleWhileRevalidatePolicy, Object?>> get fields {
    return [
      ZorphyDescriptorField<StaleWhileRevalidatePolicy, Object?>(
        'maxAge',
        (entity) => entity.maxAge,
        (entity, value) => entity.copyWith(maxAge: value as Duration),
      ),
    ];
  }

  Map<String, Object?> toWire(StaleWhileRevalidatePolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<StaleWhileRevalidatePolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return StaleWhileRevalidatePolicy.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<StaleWhileRevalidatePolicy, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<StaleWhileRevalidatePolicy, Object?>?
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

/// The reflection-free value descriptor for [CachePolicy] (arrrrny/zorphy#1167).
final class _CachePolicyDescriptor
    implements ZorphyValueDescriptor<CachePolicy> {
  const _CachePolicyDescriptor._();

  static final List<ZorphyDescriptorField<CachePolicy, Object?>>
  _descriptorAllFields = [];

  static final List<String> _descriptorPointers = [];

  static final List<String> _descriptorWirePointers = [];

  String get typeName {
    return 'CachePolicy';
  }

  List<ZorphyDescriptorField<CachePolicy, Object?>> get fields {
    return [];
  }

  Map<String, Object?> toWire(CachePolicy entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<CachePolicy> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return CachePolicy.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<CachePolicy, Object?>? fieldByPath(String jsonPointer) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<CachePolicy, Object?>? _descriptorByPointer(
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

extension CachePolicyWhenE on CachePolicy {
  T when<T>({
    required T Function(NoCachePolicy) noCachePolicy,
    required T Function(CacheFirstPolicy) cacheFirstPolicy,
    required T Function(NetworkFirstPolicy) networkFirstPolicy,
    required T Function(StaleWhileRevalidatePolicy) staleWhileRevalidatePolicy,
  }) {
    return switch (this) {
      NoCachePolicy value => noCachePolicy(value),
      CacheFirstPolicy value => cacheFirstPolicy(value),
      NetworkFirstPolicy value => networkFirstPolicy(value),
      StaleWhileRevalidatePolicy value => staleWhileRevalidatePolicy(value),
    };
  }

  T maybeWhen<T>({
    T Function(NoCachePolicy)? noCachePolicy,
    T Function(CacheFirstPolicy)? cacheFirstPolicy,
    T Function(NetworkFirstPolicy)? networkFirstPolicy,
    T Function(StaleWhileRevalidatePolicy)? staleWhileRevalidatePolicy,
    required T Function() orElse,
  }) {
    final self = this;
    if (self is NoCachePolicy) {
      final callback = noCachePolicy;
      return callback == null ? orElse() : callback(self);
    }
    if (self is CacheFirstPolicy) {
      final callback = cacheFirstPolicy;
      return callback == null ? orElse() : callback(self);
    }
    if (self is NetworkFirstPolicy) {
      final callback = networkFirstPolicy;
      return callback == null ? orElse() : callback(self);
    }
    if (self is StaleWhileRevalidatePolicy) {
      final callback = staleWhileRevalidatePolicy;
      return callback == null ? orElse() : callback(self);
    }
    return orElse();
  }
}

extension NoCachePolicyMorphing on NoCachePolicy {
  CacheFirstPolicy changeToCacheFirstPolicy({Duration? ttl}) {
    return CacheFirstPolicy.fromTrusted(ttl: ttl);
  }

  NetworkFirstPolicy changeToNetworkFirstPolicy({Duration? ttl}) {
    return NetworkFirstPolicy.fromTrusted(ttl: ttl);
  }

  StaleWhileRevalidatePolicy changeToStaleWhileRevalidatePolicy({
    required Duration maxAge,
  }) {
    return StaleWhileRevalidatePolicy.fromTrusted(maxAge: maxAge);
  }
}

extension CacheFirstPolicyMorphing on CacheFirstPolicy {
  NoCachePolicy changeToNoCachePolicy() {
    return NoCachePolicy.fromTrusted();
  }

  NetworkFirstPolicy changeToNetworkFirstPolicy({Duration? ttl}) {
    return NetworkFirstPolicy.fromTrusted(ttl: ttl ?? this.ttl);
  }

  StaleWhileRevalidatePolicy changeToStaleWhileRevalidatePolicy({
    required Duration maxAge,
  }) {
    return StaleWhileRevalidatePolicy.fromTrusted(maxAge: maxAge);
  }
}

extension NetworkFirstPolicyMorphing on NetworkFirstPolicy {
  NoCachePolicy changeToNoCachePolicy() {
    return NoCachePolicy.fromTrusted();
  }

  CacheFirstPolicy changeToCacheFirstPolicy({Duration? ttl}) {
    return CacheFirstPolicy.fromTrusted(ttl: ttl ?? this.ttl);
  }

  StaleWhileRevalidatePolicy changeToStaleWhileRevalidatePolicy({
    required Duration maxAge,
  }) {
    return StaleWhileRevalidatePolicy.fromTrusted(maxAge: maxAge);
  }
}

extension StaleWhileRevalidatePolicyMorphing on StaleWhileRevalidatePolicy {
  NoCachePolicy changeToNoCachePolicy() {
    return NoCachePolicy.fromTrusted();
  }

  CacheFirstPolicy changeToCacheFirstPolicy({Duration? ttl}) {
    return CacheFirstPolicy.fromTrusted(ttl: ttl);
  }

  NetworkFirstPolicy changeToNetworkFirstPolicy({Duration? ttl}) {
    return NetworkFirstPolicy.fromTrusted(ttl: ttl);
  }
}

final class CachePolicyWireCodecs {
  CachePolicyWireCodecs._();

  static final ZorphyWireCodecTable<CachePolicy>
  table = ZorphyWireCodecTable<CachePolicy>(<ZorphyWireCodecEntry<CachePolicy>>[
    ZorphyWireCodecEntry<CachePolicy>(
      typeName: 'no_cache_policy',
      matches: (Object? value) => value is NoCachePolicy,
      encode: (CachePolicy value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          NoCachePolicy.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              NoCachePolicy.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<CachePolicy>(
      typeName: 'cache_first_policy',
      matches: (Object? value) => value is CacheFirstPolicy,
      encode: (CachePolicy value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          CacheFirstPolicy.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              CacheFirstPolicy.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<CachePolicy>(
      typeName: 'network_first_policy',
      matches: (Object? value) => value is NetworkFirstPolicy,
      encode: (CachePolicy value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          NetworkFirstPolicy.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              NetworkFirstPolicy.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
    ZorphyWireCodecEntry<CachePolicy>(
      typeName: 'stale_while_revalidate_policy',
      matches: (Object? value) => value is StaleWhileRevalidatePolicy,
      encode: (CachePolicy value) => value.toWire(),
      decode: (Map<String, Object?> wire) =>
          StaleWhileRevalidatePolicy.fromWire(wire).valueOrNull,
      decodeResult:
          (Map<String, Object?> wire, {ZorphyWireMode? mode, int? maxDepth}) =>
              StaleWhileRevalidatePolicy.fromWire(
                wire,
                mode: mode ?? ZorphyWireMode.tolerant,
                maxDepth: maxDepth ?? 64,
              ),
    ),
  ]);
}
