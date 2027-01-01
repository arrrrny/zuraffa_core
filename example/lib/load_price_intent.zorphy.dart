// dart format width=80
part of 'load_price_intent.dart';

// ignore_for_file: type=lint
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

/// Typed lenses over [LoadPriceIntent] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `LoadPriceIntent.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class LoadPriceIntentLenses {
  const LoadPriceIntentLenses();

  ZorphyLens<LoadPriceIntent, String> get sku =>
      const ZorphyLens<LoadPriceIntent, String>(
        path: LoadPriceIntent.skuPointer,
        get: _getSku,
        set: _setSku,
      );

  static String _getSku(LoadPriceIntent root) => root.sku;

  static LoadPriceIntent _setSku(LoadPriceIntent root, String value) =>
      root.copyWith(sku: value);
}

final class LoadPriceIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ZfaReplayDeclaringIntent {
  LoadPriceIntent({required this.sku});

  final String sku;

  static const ZorphyIntentDescriptor<LoadPriceIntent> descriptor =
      _LoadPriceIntentDescriptor._();

  static const LoadPriceIntentLenses lenses = LoadPriceIntentLenses();

  static const String skuPointer = '/sku';

  static ZorphyBoundaryResult<LoadPriceIntent> fromWire(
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
      return BoundaryErr<LoadPriceIntent>(
        targetType: 'LoadPriceIntent',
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
    final Object? tag = rawMap['kind'];
    if (tag != 'load_price_intent') {
      violations.add(
        FieldViolation(
          path: '/kind',
          expected: 'load_price_intent',
          actual: _boundaryDescribe(tag),
        ),
      );
    }
    if (mode == ZorphyWireMode.strict) {
      for (final key in rawMap.keys) {
        if (!<String>{'sku', 'kind'}.contains(key)) {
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
    final Object? raw_sku = rawMap['sku'];
    final String? _sku = _boundaryAs<String>(raw_sku, '/sku', violations);
    if (violations.isNotEmpty) {
      return BoundaryErr<LoadPriceIntent>(
        targetType: 'LoadPriceIntent',
        violations: violations,
      );
    }
    return BoundaryOk<LoadPriceIntent>(LoadPriceIntent(sku: _sku!));
  }

  String get intentName => r'LoadPriceIntent';

  bool get replaySafe => true;

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding $intentName',
      );
    }
    return <String, Object?>{'kind': 'load_price_intent', 'sku': this.sku};
  }

  String intentDigest() =>
      ZorphyIntentDigest.compute(intentName, {'sku': this.sku});

  LoadPriceIntentCopyWith get copyWith => _LoadPriceIntentCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (_zorphyIntentIdentical(this, other)) return true;
    return other is LoadPriceIntent && this.sku == other.sku;
  }

  @override
  int get hashCode => Object.hashAll([sku]);

  /// Resolves a JSON Pointer into a [ZorphyLens] over [LoadPriceIntent].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<LoadPriceIntent, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      skuPointer => ZorphyLens<LoadPriceIntent, Object?>(
        path: skuPointer,
        get: (root) => root.sku,
        set: (root, value) => root.copyWith(sku: value as String),
      ),
      _ => null,
    };
  }
}

abstract interface class LoadPriceIntentCopyWith {
  LoadPriceIntent call({String? sku});
}

final class _LoadPriceIntentCopyWith implements LoadPriceIntentCopyWith {
  const _LoadPriceIntentCopyWith(this._value);

  final LoadPriceIntent _value;

  @override
  LoadPriceIntent call({Object? sku}) {
    _value;
    return LoadPriceIntent(sku: sku == null ? _value.sku : sku as String);
  }
}

class _LoadPriceIntentDescriptor
    implements ZorphyIntentDescriptor<LoadPriceIntent> {
  const _LoadPriceIntentDescriptor._();

  String get intentName => r'LoadPriceIntent';

  bool get replaySafe => true;

  String get discriminator => r'kind';

  ZorphyBoundaryResult<LoadPriceIntent> fromWire(Map<String, Object?> raw) {
    return fromWireWith(raw, const <Type, Object? Function(Object?)>{});
  }

  ZorphyBoundaryResult<LoadPriceIntent> fromWireWith(
    Map<String, Object?> raw,
    Map<Type, Object? Function(Object?)> decoders,
  ) {
    return LoadPriceIntent.fromWire(raw);
  }
}

bool _zorphyIntentIdentical(Object? a, Object? b) {
  return identical(a, b);
}

class LoadPriceIntentMockData {
  LoadPriceIntentMockData._();

  static LoadPriceIntent single({int seed = 0, int depth = 0}) {
    return LoadPriceIntent(sku: 'sku-${seed}');
  }

  static LoadPriceIntent? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<LoadPriceIntent> list({int count = 10}) {
    return List<LoadPriceIntent>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class LoadPriceIntentWireFixtures {
  LoadPriceIntentWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return LoadPriceIntentMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('sku'));
    maps.add(Map<String, Object?>.of(base)..['sku'] = 12345);
    return maps;
  }
}

final class LoadPriceIntentWireCodecs {
  LoadPriceIntentWireCodecs._();

  static final ZorphyWireCodecTable<LoadPriceIntent> table =
      ZorphyWireCodecTable<LoadPriceIntent>(
        <ZorphyWireCodecEntry<LoadPriceIntent>>[
          ZorphyWireCodecEntry<LoadPriceIntent>(
            typeName: 'load_price_intent',
            matches: (Object? value) => value is LoadPriceIntent,
            encode: (LoadPriceIntent value) => value.toWire(),
            decode: (Map<String, Object?> wire) =>
                LoadPriceIntent.fromWire(wire).valueOrNull,
            decodeResult:
                (
                  Map<String, Object?> wire, {
                  ZorphyWireMode? mode,
                  int? maxDepth,
                }) => LoadPriceIntent.fromWire(
                  wire,
                  mode: mode ?? ZorphyWireMode.tolerant,
                  maxDepth: maxDepth ?? 64,
                ),
          ),
        ],
      );
}
