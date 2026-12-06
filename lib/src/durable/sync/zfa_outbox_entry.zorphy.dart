// dart format width=80
part of 'zfa_outbox_entry.dart';

// ignore_for_file: UNNECESSARY_CAST
// ignore_for_file: type=lint
final class ZfaOutboxEntry implements ZorphyValueBase {
  const ZfaOutboxEntry.fromTrusted({
    required this.entryId,
    required this.entityType,
    required this.entityKey,
    required this.patch,
    required this.sequence,
  });

  final String entryId;

  final String entityType;

  final String entityKey;

  final String patch;

  final int sequence;

  static const ZfaOutboxEntryLenses lenses = ZfaOutboxEntryLenses();

  ZfaOutboxEntryCopyWith get copyWith => _ZfaOutboxEntryCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaOutboxEntry &&
        this.entryId == other.entryId &&
        this.entityType == other.entityType &&
        this.entityKey == other.entityKey &&
        this.patch == other.patch &&
        this.sequence == other.sequence;
  }

  @override
  int get hashCode =>
      Object.hashAll([entryId, entityType, entityKey, patch, sequence]);

  @override
  String toString() =>
      'ZfaOutboxEntry(entryId: ${entryId}, entityType: ${entityType}, entityKey: ${entityKey}, patch: ${patch}, sequence: ${sequence})';

  static ZorphyBoundaryResult<ZfaOutboxEntry> fromWire(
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
      return BoundaryErr<ZfaOutboxEntry>(
        targetType: 'ZfaOutboxEntry',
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
          'entryId',
          'entityType',
          'entityKey',
          'patch',
          'sequence',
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
    final Object? raw_entryId = rawMap['entryId'];
    final String? _entryId = _boundaryAs<String>(
      raw_entryId,
      '/entryId',
      violations,
    );
    final Object? raw_entityType = rawMap['entityType'];
    final String? _entityType = _boundaryAs<String>(
      raw_entityType,
      '/entityType',
      violations,
    );
    final Object? raw_entityKey = rawMap['entityKey'];
    final String? _entityKey = _boundaryAs<String>(
      raw_entityKey,
      '/entityKey',
      violations,
    );
    final Object? raw_patch = rawMap['patch'];
    final String? _patch = _boundaryAs<String>(raw_patch, '/patch', violations);
    final Object? raw_sequence = rawMap['sequence'];
    final int? _sequence = _boundaryAs<int>(
      raw_sequence,
      '/sequence',
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaOutboxEntry>(
        targetType: 'ZfaOutboxEntry',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaOutboxEntry>(
      ZfaOutboxEntry.fromTrusted(
        entryId: _entryId!,
        entityType: _entityType!,
        entityKey: _entityKey!,
        patch: _patch!,
        sequence: _sequence!,
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth 64 while encoding ZfaOutboxEntry',
      );
    }
    final map = <String, Object?>{};
    map['entryId'] = this.entryId;
    map['entityType'] = this.entityType;
    map['entityKey'] = this.entityKey;
    map['patch'] = this.patch;
    map['sequence'] = this.sequence;
    return map;
  }

  static ZorphyBoundaryResult<ZfaOutboxEntry> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaOutboxEntry.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaOutboxEntry].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaOutboxEntry, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      '/entryId' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/entryId',
        get: (root) => root.entryId,
        set: (root, value) => root.copyWith(entryId: value as String),
      ),
      '/entityType' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/entityType',
        get: (root) => root.entityType,
        set: (root, value) => root.copyWith(entityType: value as String),
      ),
      '/entityKey' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/entityKey',
        get: (root) => root.entityKey,
        set: (root, value) => root.copyWith(entityKey: value as String),
      ),
      '/patch' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/patch',
        get: (root) => root.patch,
        set: (root, value) => root.copyWith(patch: value as String),
      ),
      '/sequence' => ZorphyLens<ZfaOutboxEntry, Object?>(
        path: '/sequence',
        get: (root) => root.sequence,
        set: (root, value) => root.copyWith(sequence: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaOutboxEntryCopyWith {
  ZfaOutboxEntry call({
    String? entryId,
    String? entityType,
    String? entityKey,
    String? patch,
    int? sequence,
  });
}

final class _ZfaOutboxEntryCopyWith implements ZfaOutboxEntryCopyWith {
  const _ZfaOutboxEntryCopyWith(this._value);

  final ZfaOutboxEntry _value;

  @override
  ZfaOutboxEntry call({
    Object? entryId,
    Object? entityType,
    Object? entityKey,
    Object? patch,
    Object? sequence,
  }) {
    _value;
    return ZfaOutboxEntry.fromTrusted(
      entryId: entryId == null ? _value.entryId : entryId as String,
      entityType: entityType == null ? _value.entityType : entityType as String,
      entityKey: entityKey == null ? _value.entityKey : entityKey as String,
      patch: patch == null ? _value.patch : patch as String,
      sequence: sequence == null ? _value.sequence : sequence as int,
    );
  }
}

class ZfaOutboxEntryMockData {
  ZfaOutboxEntryMockData._();

  static ZfaOutboxEntry single({int seed = 0}) {
    return ZfaOutboxEntry.fromTrusted(
      entryId: 'entryid-${seed}',
      entityType: 'entitytype-${seed}',
      entityKey: 'entitykey-${seed}',
      patch: 'patch-${seed}',
      sequence: seed % 97 + 337,
    );
  }

  static List<ZfaOutboxEntry> list({int count = 10}) {
    return List<ZfaOutboxEntry>.generate(count, (index) => single(seed: index));
  }
}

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

/// Typed lenses over [ZfaOutboxEntry] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaOutboxEntry.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaOutboxEntryLenses {
  const ZfaOutboxEntryLenses();

  ZorphyLens<ZfaOutboxEntry, String> get entryId =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: '/entryId',
        get: _getEntryId,
        set: _setEntryId,
      );

  static String _getEntryId(ZfaOutboxEntry root) => root.entryId;

  static ZfaOutboxEntry _setEntryId(ZfaOutboxEntry root, String value) =>
      root.copyWith(entryId: value);

  ZorphyLens<ZfaOutboxEntry, String> get entityType =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: '/entityType',
        get: _getEntityType,
        set: _setEntityType,
      );

  static String _getEntityType(ZfaOutboxEntry root) => root.entityType;

  static ZfaOutboxEntry _setEntityType(ZfaOutboxEntry root, String value) =>
      root.copyWith(entityType: value);

  ZorphyLens<ZfaOutboxEntry, String> get entityKey =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: '/entityKey',
        get: _getEntityKey,
        set: _setEntityKey,
      );

  static String _getEntityKey(ZfaOutboxEntry root) => root.entityKey;

  static ZfaOutboxEntry _setEntityKey(ZfaOutboxEntry root, String value) =>
      root.copyWith(entityKey: value);

  ZorphyLens<ZfaOutboxEntry, String> get patch =>
      const ZorphyLens<ZfaOutboxEntry, String>(
        path: '/patch',
        get: _getPatch,
        set: _setPatch,
      );

  static String _getPatch(ZfaOutboxEntry root) => root.patch;

  static ZfaOutboxEntry _setPatch(ZfaOutboxEntry root, String value) =>
      root.copyWith(patch: value);

  ZorphyLens<ZfaOutboxEntry, int> get sequence =>
      const ZorphyLens<ZfaOutboxEntry, int>(
        path: '/sequence',
        get: _getSequence,
        set: _setSequence,
      );

  static int _getSequence(ZfaOutboxEntry root) => root.sequence;

  static ZfaOutboxEntry _setSequence(ZfaOutboxEntry root, int value) =>
      root.copyWith(sequence: value);
}

/// Typed field descriptors over [ZfaOutboxEntry] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaOutboxEntryFields.all`.
abstract final class ZfaOutboxEntryFields {
  static const ZorphyField<ZfaOutboxEntry, String> entryId =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'entryId',
        jsonKey: 'entryId',
        pointer: '/entryId',
        get: _getEntryId,
        set: _setEntryId,
      );

  static const ZorphyField<ZfaOutboxEntry, String> entityType =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'entityType',
        jsonKey: 'entityType',
        pointer: '/entityType',
        get: _getEntityType,
        set: _setEntityType,
      );

  static const ZorphyField<ZfaOutboxEntry, String> entityKey =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'entityKey',
        jsonKey: 'entityKey',
        pointer: '/entityKey',
        get: _getEntityKey,
        set: _setEntityKey,
      );

  static const ZorphyField<ZfaOutboxEntry, String> patch =
      ZorphyField<ZfaOutboxEntry, String>(
        name: 'patch',
        jsonKey: 'patch',
        pointer: '/patch',
        get: _getPatch,
        set: _setPatch,
      );

  static const ZorphyField<ZfaOutboxEntry, int> sequence =
      ZorphyField<ZfaOutboxEntry, int>(
        name: 'sequence',
        jsonKey: 'sequence',
        pointer: '/sequence',
        get: _getSequence,
        set: _setSequence,
      );

  static final List<ZorphyField<ZfaOutboxEntry, Object?>> all =
      List.unmodifiable([
        entryId.asObject,
        entityType.asObject,
        entityKey.asObject,
        patch.asObject,
        sequence.asObject,
      ]);

  static String _getEntryId(ZfaOutboxEntry root) => root.entryId;

  static ZfaOutboxEntry _setEntryId(ZfaOutboxEntry root, String value) =>
      root.copyWith(entryId: value);

  static String _getEntityType(ZfaOutboxEntry root) => root.entityType;

  static ZfaOutboxEntry _setEntityType(ZfaOutboxEntry root, String value) =>
      root.copyWith(entityType: value);

  static String _getEntityKey(ZfaOutboxEntry root) => root.entityKey;

  static ZfaOutboxEntry _setEntityKey(ZfaOutboxEntry root, String value) =>
      root.copyWith(entityKey: value);

  static String _getPatch(ZfaOutboxEntry root) => root.patch;

  static ZfaOutboxEntry _setPatch(ZfaOutboxEntry root, String value) =>
      root.copyWith(patch: value);

  static int _getSequence(ZfaOutboxEntry root) => root.sequence;

  static ZfaOutboxEntry _setSequence(ZfaOutboxEntry root, int value) =>
      root.copyWith(sequence: value);
}
