// dart format width=80
part of 'load_price_intent.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
String _boundaryDescribe(Object? value) {
  if (value == null) return 'null';
  final text = value.toString();
  final clipped = text.length > 60 ? '${text.substring(0, 60)}…' : text;
  return '${value.runtimeType} ("$clipped")';
}

T? _boundaryAs<T>(Object? value, String path, List<FieldViolation> violations) {
  if (value is T) return value;
  violations.add(
    FieldViolation(
      path: path,
      expected: '$T',
      actual: _boundaryDescribe(value),
    ),
  );
  return null;
}

class LoadPriceIntent
    implements
        ZorphyIntentBase,
        ZorphyBoundedWireEncodable,
        ZorphyIntentDigestible,
        ZfaReplayDeclaringIntent {
  LoadPriceIntent({required this.sku});

  final String sku;

  static const ZorphyIntentDescriptor<LoadPriceIntent> descriptor =
      _LoadPriceIntentDescriptor._();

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
