// dart format width=80
part of 'zfa_wire_patch_fixture.dart';

// ignore_for_file: type=lint
final class ZfaWireDraft
    implements ZorphyEntityBase<String>, ZorphyBoundedWireEncodable {
  const ZfaWireDraft.fromTrusted({
    required this.id,
    required this.name,
    required this.revision,
  });

  final String id;

  final String name;

  final int revision;

  static const ZfaWireDraftLenses lenses = ZfaWireDraftLenses();

  static const ZorphySingleKeyDescriptor<ZfaWireDraft> descriptor =
      _ZfaWireDraftDescriptor._();

  static const String idPointer = '/id';

  static const String namePointer = '/name';

  static const String revisionPointer = '/revision';

  ZfaWireDraftCopyWith get copyWith => _ZfaWireDraftCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaWireDraft &&
        this.id == other.id &&
        this.name == other.name &&
        this.revision == other.revision;
  }

  @override
  int get hashCode => Object.hashAll([id, name, revision]);

  @override
  String toString() =>
      'ZfaWireDraft(id: ${id}, name: ${name}, revision: ${revision})';

  String get principalKey => id;

  static ZorphyBoundaryResult<ZfaWireDraft> fromWire(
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
      return BoundaryErr<ZfaWireDraft>(
        targetType: 'ZfaWireDraft',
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
        if (!<String>{'id', 'name', 'revision'}.contains(key)) {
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
    final Object? raw_id = rawMap['id'];
    final String? _id = _boundaryAs<String>(raw_id, idPointer, violations);
    final Object? raw_name = rawMap['name'];
    final String? _name = _boundaryAs<String>(
      raw_name,
      namePointer,
      violations,
    );
    final Object? raw_revision = rawMap['revision'];
    final int? _revision = _boundaryAs<int>(
      raw_revision,
      revisionPointer,
      violations,
    );
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaWireDraft>(
        targetType: 'ZfaWireDraft',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaWireDraft>(
      ZfaWireDraft.fromTrusted(id: _id!, name: _name!, revision: _revision!),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaWireDraft',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['name'] = this.name;
    map['revision'] = this.revision;
    return map;
  }

  static ZorphyBoundaryResult<ZfaWireDraft> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaWireDraft.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaWireDraft].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaWireDraft, Object?>? resolvePath(String pointer) {
    return switch (pointer) {
      idPointer => ZorphyLens<ZfaWireDraft, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      namePointer => ZorphyLens<ZfaWireDraft, Object?>(
        path: namePointer,
        get: (root) => root.name,
        set: (root, value) => root.copyWith(name: value as String),
      ),
      revisionPointer => ZorphyLens<ZfaWireDraft, Object?>(
        path: revisionPointer,
        get: (root) => root.revision,
        set: (root, value) => root.copyWith(revision: value as int),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaWireDraftCopyWith {
  ZfaWireDraft call({String? id, String? name, int? revision});
}

final class _ZfaWireDraftCopyWith implements ZfaWireDraftCopyWith {
  const _ZfaWireDraftCopyWith(this._value);

  final ZfaWireDraft _value;

  @override
  ZfaWireDraft call({Object? id, Object? name, Object? revision}) {
    _value;
    return ZfaWireDraft.fromTrusted(
      id: id == null ? _value.id : id as String,
      name: name == null ? _value.name : name as String,
      revision: revision == null ? _value.revision : revision as int,
    );
  }
}

final class ZfaWireDraftPatch implements ZorphyPatch<ZfaWireDraft> {
  ZfaWireDraftPatch({
    PatchValue<String> id = const PatchValue.unchanged(),
    PatchValue<String> name = const PatchValue.unchanged(),
    PatchValue<int> revision = const PatchValue.unchanged(),
  }) : id = id,
       name = name,
       revision = revision;

  final PatchValue<String> id;

  final PatchValue<String> name;

  final PatchValue<int> revision;

  ZfaWireDraftPatch withId(String value) {
    return ZfaWireDraftPatch(
      id: PatchValue.set(value),
      name: this.name,
      revision: this.revision,
    );
  }

  ZfaWireDraftPatch withName(String value) {
    return ZfaWireDraftPatch(
      id: this.id,
      name: PatchValue.set(value),
      revision: this.revision,
    );
  }

  ZfaWireDraftPatch withRevision(int value) {
    return ZfaWireDraftPatch(
      id: this.id,
      name: this.name,
      revision: PatchValue.set(value),
    );
  }

  @override
  bool get isEmpty {
    return id.isUnchanged && name.isUnchanged && revision.isUnchanged;
  }

  @override
  bool get isNotEmpty {
    return !isEmpty;
  }

  @override
  Set<String> get changedPaths {
    final paths = <String>{};
    for (final pointer in this.id.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ZfaWireDraft.idPointer
            : '${ZfaWireDraft.idPointer}$pointer',
      );
    }
    for (final pointer in this.name.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ZfaWireDraft.namePointer
            : '${ZfaWireDraft.namePointer}$pointer',
      );
    }
    for (final pointer in this.revision.changedPaths) {
      paths.add(
        pointer.isEmpty
            ? ZfaWireDraft.revisionPointer
            : '${ZfaWireDraft.revisionPointer}$pointer',
      );
    }
    return paths;
  }

  @override
  ZfaWireDraft apply(covariant ZfaWireDraft target) {
    if (isEmpty) return target;
    return target.copyWith(
      id: this.id.isUnchanged ? target.id : this.id.valueOrNull,
      name: this.name.isUnchanged ? target.name : this.name.valueOrNull,
      revision: this.revision.isUnchanged
          ? target.revision
          : this.revision.valueOrNull,
    );
  }

  @override
  ZfaWireDraftPatch compose(ZorphyPatch<ZfaWireDraft> next) {
    if (next.isEmpty) return this;
    if (next is! ZfaWireDraftPatch) {
      throw ArgumentError.value(
        next,
        'next',
        'ZfaWireDraftPatch cannot compose ${next.runtimeType}',
      );
    }
    if (isEmpty) return next;
    return ZfaWireDraftPatch(
      id: next.id.isUnchanged ? this.id : next.id,
      name: next.name.isUnchanged ? this.name : next.name,
      revision: next.revision.isUnchanged ? this.revision : next.revision,
    );
  }

  @override
  ZfaWireDraftPatch invert(ZfaWireDraft before) {
    return ZfaWireDraftPatch(
      id: this.id.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.id),
      name: this.name.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.name),
      revision: this.revision.isUnchanged
          ? const PatchValue.unchanged()
          : PatchValue.set(before.revision),
    );
  }

  @override
  Map<String, Object?> toWire() {
    final wire = <String, Object?>{};
    if (this.id.isSet) wire['id'] = this.id.valueOrNull;
    if (this.name.isSet) wire['name'] = this.name.valueOrNull;
    if (this.revision.isSet) wire['revision'] = this.revision.valueOrNull;
    return wire;
  }

  Map<String, Object?> toEnvelope({Object? principalKey}) {
    return <String, Object?>{
      'entityType': 'ZfaWireDraft',
      'patchKind': 'ZfaWireDraft',
      'principalKey': principalKey,
      'ops': toWire(),
    };
  }

  static ZfaWireDraftPatch diff(ZfaWireDraft previous, ZfaWireDraft next) {
    if (identical(previous, next)) return ZfaWireDraftPatch();
    final patch_id = previous.id != next.id
        ? PatchValue<String>.set(next.id)
        : const PatchValue<String>.unchanged();
    final patch_name = previous.name != next.name
        ? PatchValue<String>.set(next.name)
        : const PatchValue<String>.unchanged();
    final patch_revision = previous.revision != next.revision
        ? PatchValue<int>.set(next.revision)
        : const PatchValue<int>.unchanged();
    return ZfaWireDraftPatch(
      id: patch_id,
      name: patch_name,
      revision: patch_revision,
    );
  }

  static ZorphyBoundaryResult<ZfaWireDraftPatch> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
    int depth = 0,
    int maxDepth = 64,
  }) {
    final violations = <FieldViolation>[];
    final ops = ZorphyPatchWire.opsOf(raw, '', violations);
    final prefix = ZorphyPatchWire.opsPathOf(raw);
    PatchValue<String>? idValue;
    if (ops != null && ops.containsKey('id')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['id'],
        '$prefix/id',
        violations,
      );
      idValue = (() {
        final idDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/id',
          violations,
        );
        return idDecoded == null ? null : PatchValue<String>.set(idDecoded);
      })();
    }
    PatchValue<String>? nameValue;
    if (ops != null && ops.containsKey('name')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['name'],
        '$prefix/name',
        violations,
      );
      nameValue = (() {
        final nameDecoded = ZorphyPatchWire.as<String>(
          rawValue,
          '$prefix/name',
          violations,
        );
        return nameDecoded == null ? null : PatchValue<String>.set(nameDecoded);
      })();
    }
    PatchValue<int>? revisionValue;
    if (ops != null && ops.containsKey('revision')) {
      final Object? rawValue = ZorphyPatchWire.fieldValue(
        ops['revision'],
        '$prefix/revision',
        violations,
      );
      revisionValue = (() {
        final revisionDecoded = ZorphyPatchWire.as<int>(
          rawValue,
          '$prefix/revision',
          violations,
        );
        return revisionDecoded == null
            ? null
            : PatchValue<int>.set(revisionDecoded);
      })();
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaWireDraftPatch>(
        targetType: 'ZfaWireDraftPatch',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaWireDraftPatch>(
      ZfaWireDraftPatch(
        id: idValue ?? const PatchValue<String>.unchanged(),
        name: nameValue ?? const PatchValue<String>.unchanged(),
        revision: revisionValue ?? const PatchValue<int>.unchanged(),
      ),
    );
  }
}

class ZfaWireDraftMockData {
  ZfaWireDraftMockData._();

  static ZfaWireDraft single({int seed = 0, int depth = 0}) {
    return ZfaWireDraft.fromTrusted(
      id: 'id-${seed}',
      name: 'name-${seed}',
      revision: seed % 97 + 379,
    );
  }

  static ZfaWireDraft? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaWireDraft> list({int count = 10}) {
    return List<ZfaWireDraft>.generate(count, (index) => single(seed: index));
  }

  static ZfaWireDraftPatch samplePatch() {
    var patch = ZfaWireDraftPatch();
    patch = patch.withId('id-${0}');
    patch = patch.withName('name-${0}');
    patch = patch.withRevision(0 % 97 + 379);
    return patch;
  }
}

class ZfaWireDraftWireFixtures {
  ZfaWireDraftWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaWireDraftMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('name'));
    maps.add(Map<String, Object?>.of(base)..['name'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('revision'));
    maps.add(Map<String, Object?>.of(base)..['revision'] = 'not-an-int');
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

/// Typed lenses over [ZfaWireDraft] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaWireDraft.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaWireDraftLenses {
  const ZfaWireDraftLenses();

  ZorphyLens<ZfaWireDraft, String> get id =>
      const ZorphyLens<ZfaWireDraft, String>(
        path: ZfaWireDraft.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(ZfaWireDraft root) => root.id;

  static ZfaWireDraft _setId(ZfaWireDraft root, String value) =>
      root.copyWith(id: value);

  ZorphyLens<ZfaWireDraft, String> get name =>
      const ZorphyLens<ZfaWireDraft, String>(
        path: ZfaWireDraft.namePointer,
        get: _getName,
        set: _setName,
      );

  static String _getName(ZfaWireDraft root) => root.name;

  static ZfaWireDraft _setName(ZfaWireDraft root, String value) =>
      root.copyWith(name: value);

  ZorphyLens<ZfaWireDraft, int> get revision =>
      const ZorphyLens<ZfaWireDraft, int>(
        path: ZfaWireDraft.revisionPointer,
        get: _getRevision,
        set: _setRevision,
      );

  static int _getRevision(ZfaWireDraft root) => root.revision;

  static ZfaWireDraft _setRevision(ZfaWireDraft root, int value) =>
      root.copyWith(revision: value);
}

/// Typed field descriptors over [ZfaWireDraft] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaWireDraftFields.all`.
abstract final class ZfaWireDraftFields {
  static const ZorphyField<ZfaWireDraft, String> id =
      ZorphyField<ZfaWireDraft, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: ZfaWireDraft.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<ZfaWireDraft, String> name =
      ZorphyField<ZfaWireDraft, String>(
        name: 'name',
        jsonKey: 'name',
        pointer: ZfaWireDraft.namePointer,
        get: _getName,
        set: _setName,
      );

  static const ZorphyField<ZfaWireDraft, int> revision =
      ZorphyField<ZfaWireDraft, int>(
        name: 'revision',
        jsonKey: 'revision',
        pointer: ZfaWireDraft.revisionPointer,
        get: _getRevision,
        set: _setRevision,
      );

  static final List<ZorphyField<ZfaWireDraft, Object?>> all = List.unmodifiable(
    [id.asObject, name.asObject, revision.asObject],
  );

  static String _getId(ZfaWireDraft root) => root.id;

  static ZfaWireDraft _setId(ZfaWireDraft root, String value) =>
      root.copyWith(id: value);

  static String _getName(ZfaWireDraft root) => root.name;

  static ZfaWireDraft _setName(ZfaWireDraft root, String value) =>
      root.copyWith(name: value);

  static int _getRevision(ZfaWireDraft root) => root.revision;

  static ZfaWireDraft _setRevision(ZfaWireDraft root, int value) =>
      root.copyWith(revision: value);
}

/// The reflection-free descriptor for [ZfaWireDraft] (issue #251).
final class _ZfaWireDraftDescriptor
    implements
        ZorphySingleKeyDescriptor<ZfaWireDraft>,
        ZorphyPatchWireDecodable<ZfaWireDraft>,
        ZorphyKeyMapDigestible<ZfaWireDraft>,
        ZorphySingleKeyDigestible<ZfaWireDraft> {
  const _ZfaWireDraftDescriptor._();

  static final List<ZorphyDescriptorField<ZfaWireDraft, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaWireDraft, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<ZfaWireDraft, Object?>(
      'name',
      (entity) => entity.name,
      (entity, value) => entity.copyWith(name: value as String),
    )),
    (ZorphyDescriptorField<ZfaWireDraft, Object?>(
      'revision',
      (entity) => entity.revision,
      (entity, value) => entity.copyWith(revision: value as int),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaWireDraft.idPointer,
    ZfaWireDraft.namePointer,
    ZfaWireDraft.revisionPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaWireDraft.idPointer,
    ZfaWireDraft.namePointer,
    ZfaWireDraft.revisionPointer,
  ];

  String get typeName {
    return 'ZfaWireDraft';
  }

  int get schemaVersion {
    return 1;
  }

  Map<String, Object?> Function(Map<String, Object?> raw, int fromVersion)?
  get migrateWire {
    return null;
  }

  List<ZorphyDescriptorField<ZfaWireDraft, Object?>> get principalKeyFields {
    return [
      ZorphyDescriptorField<ZfaWireDraft, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
    ];
  }

  ZorphyDescriptorField<ZfaWireDraft, Object?> get principalKeyField {
    return principalKeyFields.single;
  }

  Map<String, Object?> encodeKey(ZfaWireDraft entity) {
    return <String, Object?>{'id': entity.id};
  }

  ZorphyBoundaryResult<void> validateKey(ZfaWireDraft entity) {
    final violations = <FieldViolation>[];
    if (violations.isEmpty) return const BoundaryOk<void>(null);
    return BoundaryErr<void>(
      targetType: 'ZfaWireDraft',
      violations: List<FieldViolation>.unmodifiable(violations),
    );
  }

  String keyDigest(ZfaWireDraft entity) {
    return _keySegment('id', entity.id);
  }

  static String _keySegment(String field, Object? value) {
    final text = value == null ? '' : value.toString();
    final tag = value == null ? '~' : '=';
    return '${field.length}:$field^@$tag${text.length}:$text|';
  }

  String keyDigestOf(Object key) {
    if (key is! String) {
      throw ArgumentError.value(key, 'id', 'expected String');
    }
    return _keySegment('id', key);
  }

  Object? keyComponent(ZfaWireDraft entity, String field) {
    switch (field) {
      case 'id':
        return entity.id;
    }
    return null;
  }

  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> key) {
    final violations = <FieldViolation>[];
    final c0 = key['id'];
    if (c0 is! String) {
      violations.add(
        FieldViolation(
          path: ZfaWireDraft.idPointer,
          expected: 'String',
          actual: c0 == null ? 'null' : c0.runtimeType.toString(),
          code: c0 == null ? 'missing_principal_key' : 'invalid_principal_key',
        ),
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr(
        targetType: 'ZfaWireDraft',
        violations: List<FieldViolation>.unmodifiable(violations),
      );
    }
    return BoundaryOk(c0 as String);
  }

  List<ZorphyDescriptorField<ZfaWireDraft, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaWireDraft, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<ZfaWireDraft, Object?>(
        'name',
        (entity) => entity.name,
        (entity, value) => entity.copyWith(name: value as String),
      ),
      ZorphyDescriptorField<ZfaWireDraft, Object?>(
        'revision',
        (entity) => entity.revision,
        (entity, value) => entity.copyWith(revision: value as int),
      ),
    ];
  }

  List<ZorphyIndex<ZfaWireDraft>> get indexes {
    return const <ZorphyIndex<ZfaWireDraft>>[];
  }

  ZorphyPatch<ZfaWireDraft> diff(ZfaWireDraft previous, ZfaWireDraft next) {
    return ZfaWireDraftPatch.diff(previous, next);
  }

  ZfaWireDraft applyPatch(
    ZfaWireDraft entity,
    ZorphyPatch<ZfaWireDraft> patch,
  ) {
    return patch.apply(entity);
  }

  Map<String, Object?> toWire(ZfaWireDraft entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaWireDraft> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaWireDraft.fromWire(raw, mode: mode);
  }

  ZorphyBoundaryResult<ZorphyPatch<ZfaWireDraft>> patchFromWire(
    Map<String, Object?> raw,
  ) {
    return ZfaWireDraftPatch.fromWire(raw)
        .fold<ZorphyBoundaryResult<ZorphyPatch<ZfaWireDraft>>>(
          (value) => BoundaryOk<ZorphyPatch<ZfaWireDraft>>(value),
          (error) => BoundaryErr<ZorphyPatch<ZfaWireDraft>>(
            targetType: error.targetType,
            violations: error.violations,
          ),
        );
  }

  ZorphyBoundaryResult<String> keyDigestFromMap(Map<String, Object?> key) {
    final decoded = decodeKey(key);
    return decoded.fold<ZorphyBoundaryResult<String>>(
      (value) => BoundaryOk<String>(_keySegment('id', value)),
      (error) => BoundaryErr<String>(
        targetType: error.targetType,
        violations: error.violations,
      ),
    );
  }

  Object principalKeyOf(ZfaWireDraft entity) {
    return entity.id;
  }

  ZorphyDescriptorField<ZfaWireDraft, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  Set<String> conflictingPaths(
    ZorphyPatch<ZfaWireDraft> a,
    ZorphyPatch<ZfaWireDraft> b,
  ) {
    return a.conflictingPaths(b);
  }

  ZorphyPatch<ZfaWireDraft> composePatches(
    ZorphyPatch<ZfaWireDraft> base,
    ZorphyPatch<ZfaWireDraft> next,
  ) {
    return base.compose(next);
  }

  static ZorphyDescriptorField<ZfaWireDraft, Object?>? _descriptorByPointer(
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
