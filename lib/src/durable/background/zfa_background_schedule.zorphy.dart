// dart format width=80
part of 'zfa_background_schedule.dart';

// ignore_for_file: type=lint
final class ZfaBackgroundSchedule
    implements ZorphyValueBase, ZorphyBoundedWireEncodable {
  /// Mirrors the spec constructor, so a caller can build this value
  /// where a constant is required — an annotation, a `const` default.
  ///
  /// The parameters are FIELD FORMALS: no collection field is copied, so
  /// a mutable collection handed here becomes this value's contents.
  /// Pass an immutable collection, or use [fromTrusted], which snapshots
  /// every collection it is handed.
  const ZfaBackgroundSchedule({
    required this.id,
    required this.taskName,
    required this.interval,
    this.initialDelay = Duration.zero,
    this.requiresNetwork = false,
    this.requiresUnmetered = false,
    this.requiresCharging = false,
    this.backoffPolicy = ZfaBackgroundBackoffPolicy.none,
  });

  const ZfaBackgroundSchedule.fromTrusted({
    required this.id,
    required this.taskName,
    required this.interval,
    this.initialDelay = Duration.zero,
    this.requiresNetwork = false,
    this.requiresUnmetered = false,
    this.requiresCharging = false,
    this.backoffPolicy = ZfaBackgroundBackoffPolicy.none,
  });

  final String id;

  final String taskName;

  final Duration interval;

  final Duration initialDelay;

  final bool requiresNetwork;

  final bool requiresUnmetered;

  final bool requiresCharging;

  final ZfaBackgroundBackoffPolicy backoffPolicy;

  static const ZfaBackgroundScheduleLenses lenses =
      ZfaBackgroundScheduleLenses();

  static const ZorphyValueDescriptor<ZfaBackgroundSchedule> descriptor =
      _ZfaBackgroundScheduleDescriptor._();

  static const String idPointer = '/id';

  static const String taskNamePointer = '/taskName';

  static const String intervalPointer = '/interval';

  static const String initialDelayPointer = '/initialDelay';

  static const String requiresNetworkPointer = '/requiresNetwork';

  static const String requiresUnmeteredPointer = '/requiresUnmetered';

  static const String requiresChargingPointer = '/requiresCharging';

  static const String backoffPolicyPointer = '/backoffPolicy';

  ZfaBackgroundScheduleCopyWith get copyWith =>
      _ZfaBackgroundScheduleCopyWith(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ZfaBackgroundSchedule &&
        this.id == other.id &&
        this.taskName == other.taskName &&
        this.interval == other.interval &&
        this.initialDelay == other.initialDelay &&
        this.requiresNetwork == other.requiresNetwork &&
        this.requiresUnmetered == other.requiresUnmetered &&
        this.requiresCharging == other.requiresCharging &&
        this.backoffPolicy == other.backoffPolicy;
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    taskName,
    interval,
    initialDelay,
    requiresNetwork,
    requiresUnmetered,
    requiresCharging,
    backoffPolicy,
  ]);

  @override
  String toString() =>
      'ZfaBackgroundSchedule(id: ${id}, taskName: ${taskName}, interval: ${interval}, initialDelay: ${initialDelay}, requiresNetwork: ${requiresNetwork}, requiresUnmetered: ${requiresUnmetered}, requiresCharging: ${requiresCharging}, backoffPolicy: ${backoffPolicy})';

  static ZorphyBoundaryResult<ZfaBackgroundSchedule> fromWire(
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
      return BoundaryErr<ZfaBackgroundSchedule>(
        targetType: 'ZfaBackgroundSchedule',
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
          'id',
          'taskName',
          'interval',
          'initialDelay',
          'requiresNetwork',
          'requiresUnmetered',
          'requiresCharging',
          'backoffPolicy',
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
    final Object? raw_id = rawMap['id'];
    final String? _id = _boundaryAs<String>(raw_id, idPointer, violations);
    final Object? raw_taskName = rawMap['taskName'];
    final String? _taskName = _boundaryAs<String>(
      raw_taskName,
      taskNamePointer,
      violations,
    );
    final Object? raw_interval = rawMap['interval'];
    final Duration? _interval = ZorphyPatchWire.asDuration(
      raw_interval,
      intervalPointer,
      violations,
    );
    final Object? raw_initialDelay = rawMap['initialDelay'];
    Duration? _initialDelay;
    if (rawMap.containsKey('initialDelay')) {
      _initialDelay = ZorphyPatchWire.asDuration(
        raw_initialDelay,
        initialDelayPointer,
        violations,
      );
    }
    final Object? raw_requiresNetwork = rawMap['requiresNetwork'];
    bool? _requiresNetwork;
    if (rawMap.containsKey('requiresNetwork')) {
      _requiresNetwork = _boundaryAs<bool>(
        raw_requiresNetwork,
        requiresNetworkPointer,
        violations,
      );
    }
    final Object? raw_requiresUnmetered = rawMap['requiresUnmetered'];
    bool? _requiresUnmetered;
    if (rawMap.containsKey('requiresUnmetered')) {
      _requiresUnmetered = _boundaryAs<bool>(
        raw_requiresUnmetered,
        requiresUnmeteredPointer,
        violations,
      );
    }
    final Object? raw_requiresCharging = rawMap['requiresCharging'];
    bool? _requiresCharging;
    if (rawMap.containsKey('requiresCharging')) {
      _requiresCharging = _boundaryAs<bool>(
        raw_requiresCharging,
        requiresChargingPointer,
        violations,
      );
    }
    final Object? raw_backoffPolicy = rawMap['backoffPolicy'];
    ZfaBackgroundBackoffPolicy? _backoffPolicy;
    if (rawMap.containsKey('backoffPolicy')) {
      _backoffPolicy = ZorphyPatchWire.enumByName<ZfaBackgroundBackoffPolicy>(
        ZfaBackgroundBackoffPolicy.values,
        raw_backoffPolicy,
        backoffPolicyPointer,
        violations,
      );
    }
    if (violations.isNotEmpty) {
      return BoundaryErr<ZfaBackgroundSchedule>(
        targetType: 'ZfaBackgroundSchedule',
        violations: violations,
      );
    }
    return BoundaryOk<ZfaBackgroundSchedule>(
      ZfaBackgroundSchedule.fromTrusted(
        id: _id!,
        taskName: _taskName!,
        interval: _interval!,
        initialDelay: rawMap.containsKey('initialDelay')
            ? _initialDelay!
            : _zorphyDefault_initialDelay(),
        requiresNetwork: rawMap.containsKey('requiresNetwork')
            ? _requiresNetwork!
            : _zorphyDefault_requiresNetwork(),
        requiresUnmetered: rawMap.containsKey('requiresUnmetered')
            ? _requiresUnmetered!
            : _zorphyDefault_requiresUnmetered(),
        requiresCharging: rawMap.containsKey('requiresCharging')
            ? _requiresCharging!
            : _zorphyDefault_requiresCharging(),
        backoffPolicy: rawMap.containsKey('backoffPolicy')
            ? _backoffPolicy!
            : _zorphyDefault_backoffPolicy(),
      ),
    );
  }

  Map<String, Object?> toWire({int depth = 0, int maxDepth = 64}) {
    if (depth > maxDepth) {
      throw StateError(
        'max_depth_exceeded: depth $depth > maxDepth $maxDepth while encoding ZfaBackgroundSchedule',
      );
    }
    final map = <String, Object?>{};
    map['id'] = this.id;
    map['taskName'] = this.taskName;
    map['interval'] = this.interval.inMicroseconds;
    map['initialDelay'] = this.initialDelay.inMicroseconds;
    map['requiresNetwork'] = this.requiresNetwork;
    map['requiresUnmetered'] = this.requiresUnmetered;
    map['requiresCharging'] = this.requiresCharging;
    map['backoffPolicy'] = EnumName(this.backoffPolicy).name;
    return map;
  }

  static Duration _zorphyDefault_initialDelay() {
    return Duration.zero;
  }

  static bool _zorphyDefault_requiresNetwork() {
    return false;
  }

  static bool _zorphyDefault_requiresUnmetered() {
    return false;
  }

  static bool _zorphyDefault_requiresCharging() {
    return false;
  }

  static ZfaBackgroundBackoffPolicy _zorphyDefault_backoffPolicy() {
    return ZfaBackgroundBackoffPolicy.none;
  }

  static ZorphyBoundaryResult<ZfaBackgroundSchedule> fromJson(
    Map<String, dynamic> json,
  ) {
    return ZfaBackgroundSchedule.fromWire(json);
  }

  Map<String, dynamic> toJson() {
    return toWire();
  }

  /// Resolves a JSON Pointer into a [ZorphyLens] over [ZfaBackgroundSchedule].
  ///
  /// One switch step per segment, so a pointer costs O(depth)
  /// — no regex, no mirrors, no reflective lookup.
  ///
  /// A pointer this node does not carry answers `null`.
  static ZorphyLens<ZfaBackgroundSchedule, Object?>? resolvePath(
    String pointer,
  ) {
    return switch (pointer) {
      idPointer => ZorphyLens<ZfaBackgroundSchedule, Object?>(
        path: idPointer,
        get: (root) => root.id,
        set: (root, value) => root.copyWith(id: value as String),
      ),
      taskNamePointer => ZorphyLens<ZfaBackgroundSchedule, Object?>(
        path: taskNamePointer,
        get: (root) => root.taskName,
        set: (root, value) => root.copyWith(taskName: value as String),
      ),
      intervalPointer => ZorphyLens<ZfaBackgroundSchedule, Object?>(
        path: intervalPointer,
        get: (root) => root.interval,
        set: (root, value) => root.copyWith(interval: value as Duration),
      ),
      initialDelayPointer => ZorphyLens<ZfaBackgroundSchedule, Object?>(
        path: initialDelayPointer,
        get: (root) => root.initialDelay,
        set: (root, value) => root.copyWith(initialDelay: value as Duration),
      ),
      requiresNetworkPointer => ZorphyLens<ZfaBackgroundSchedule, Object?>(
        path: requiresNetworkPointer,
        get: (root) => root.requiresNetwork,
        set: (root, value) => root.copyWith(requiresNetwork: value as bool),
      ),
      requiresUnmeteredPointer => ZorphyLens<ZfaBackgroundSchedule, Object?>(
        path: requiresUnmeteredPointer,
        get: (root) => root.requiresUnmetered,
        set: (root, value) => root.copyWith(requiresUnmetered: value as bool),
      ),
      requiresChargingPointer => ZorphyLens<ZfaBackgroundSchedule, Object?>(
        path: requiresChargingPointer,
        get: (root) => root.requiresCharging,
        set: (root, value) => root.copyWith(requiresCharging: value as bool),
      ),
      backoffPolicyPointer => ZorphyLens<ZfaBackgroundSchedule, Object?>(
        path: backoffPolicyPointer,
        get: (root) => root.backoffPolicy,
        set: (root, value) =>
            root.copyWith(backoffPolicy: value as ZfaBackgroundBackoffPolicy),
      ),
      _ => null,
    };
  }
}

abstract interface class ZfaBackgroundScheduleCopyWith {
  ZfaBackgroundSchedule call({
    String? id,
    String? taskName,
    Duration? interval,
    Duration? initialDelay,
    bool? requiresNetwork,
    bool? requiresUnmetered,
    bool? requiresCharging,
    ZfaBackgroundBackoffPolicy? backoffPolicy,
  });
}

final class _ZfaBackgroundScheduleCopyWith
    implements ZfaBackgroundScheduleCopyWith {
  const _ZfaBackgroundScheduleCopyWith(this._value);

  final ZfaBackgroundSchedule _value;

  @override
  ZfaBackgroundSchedule call({
    Object? id,
    Object? taskName,
    Object? interval,
    Object? initialDelay,
    Object? requiresNetwork,
    Object? requiresUnmetered,
    Object? requiresCharging,
    Object? backoffPolicy,
  }) {
    _value;
    return ZfaBackgroundSchedule.fromTrusted(
      id: id == null ? _value.id : id as String,
      taskName: taskName == null ? _value.taskName : taskName as String,
      interval: interval == null ? _value.interval : interval as Duration,
      initialDelay: initialDelay == null
          ? _value.initialDelay
          : initialDelay as Duration,
      requiresNetwork: requiresNetwork == null
          ? _value.requiresNetwork
          : requiresNetwork as bool,
      requiresUnmetered: requiresUnmetered == null
          ? _value.requiresUnmetered
          : requiresUnmetered as bool,
      requiresCharging: requiresCharging == null
          ? _value.requiresCharging
          : requiresCharging as bool,
      backoffPolicy: backoffPolicy == null
          ? _value.backoffPolicy
          : backoffPolicy as ZfaBackgroundBackoffPolicy,
    );
  }
}

class ZfaBackgroundScheduleMockData {
  ZfaBackgroundScheduleMockData._();

  static ZfaBackgroundSchedule single({int seed = 0, int depth = 0}) {
    return ZfaBackgroundSchedule.fromTrusted(
      id: 'id-${seed}',
      taskName: 'taskname-${seed}',
      interval: Duration(hours: seed + 389),
      initialDelay: Duration(hours: seed + 231),
      requiresNetwork: seed.isEven,
      requiresUnmetered: (seed + 297) % 2 == 0,
      requiresCharging: (seed + 903) % 2 == 0,
      backoffPolicy: ZfaBackgroundBackoffPolicy
          .values[seed % ZfaBackgroundBackoffPolicy.values.length],
    );
  }

  static ZfaBackgroundSchedule? maybeSingle({int seed = 0, int depth = 0}) {
    try {
      return single(seed: seed, depth: depth);
    } on UnsupportedError {
      return null;
    }
  }

  static List<ZfaBackgroundSchedule> list({int count = 10}) {
    return List<ZfaBackgroundSchedule>.generate(
      count,
      (index) => single(seed: index),
    );
  }
}

class ZfaBackgroundScheduleWireFixtures {
  ZfaBackgroundScheduleWireFixtures._();

  static Map<String, Object?> validMap({int seed = 0}) {
    return ZfaBackgroundScheduleMockData.single(seed: seed).toWire();
  }

  static List<Map<String, Object?>> corruptMaps() {
    final base = validMap();
    final maps = <Map<String, Object?>>[];
    maps.add(Map<String, Object?>.of(base)..remove('id'));
    maps.add(Map<String, Object?>.of(base)..['id'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('taskName'));
    maps.add(Map<String, Object?>.of(base)..['taskName'] = 12345);
    maps.add(Map<String, Object?>.of(base)..remove('interval'));
    maps.add(Map<String, Object?>.of(base)..['requiresNetwork'] = 'not-a-bool');
    maps.add(
      Map<String, Object?>.of(base)..['requiresUnmetered'] = 'not-a-bool',
    );
    maps.add(
      Map<String, Object?>.of(base)..['requiresCharging'] = 'not-a-bool',
    );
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

/// Typed lenses over [ZfaBackgroundSchedule] — one per writable field.
///
/// Compose with `then` to reach a nested value:
/// `ZfaBackgroundSchedule.lenses.<field>.then(<Nested>.lenses.<leaf>)`.
final class ZfaBackgroundScheduleLenses {
  const ZfaBackgroundScheduleLenses();

  ZorphyLens<ZfaBackgroundSchedule, String> get id =>
      const ZorphyLens<ZfaBackgroundSchedule, String>(
        path: ZfaBackgroundSchedule.idPointer,
        get: _getId,
        set: _setId,
      );

  static String _getId(ZfaBackgroundSchedule root) => root.id;

  static ZfaBackgroundSchedule _setId(
    ZfaBackgroundSchedule root,
    String value,
  ) => root.copyWith(id: value);

  ZorphyLens<ZfaBackgroundSchedule, String> get taskName =>
      const ZorphyLens<ZfaBackgroundSchedule, String>(
        path: ZfaBackgroundSchedule.taskNamePointer,
        get: _getTaskName,
        set: _setTaskName,
      );

  static String _getTaskName(ZfaBackgroundSchedule root) => root.taskName;

  static ZfaBackgroundSchedule _setTaskName(
    ZfaBackgroundSchedule root,
    String value,
  ) => root.copyWith(taskName: value);

  ZorphyLens<ZfaBackgroundSchedule, Duration> get interval =>
      const ZorphyLens<ZfaBackgroundSchedule, Duration>(
        path: ZfaBackgroundSchedule.intervalPointer,
        get: _getInterval,
        set: _setInterval,
      );

  static Duration _getInterval(ZfaBackgroundSchedule root) => root.interval;

  static ZfaBackgroundSchedule _setInterval(
    ZfaBackgroundSchedule root,
    Duration value,
  ) => root.copyWith(interval: value);

  ZorphyLens<ZfaBackgroundSchedule, Duration> get initialDelay =>
      const ZorphyLens<ZfaBackgroundSchedule, Duration>(
        path: ZfaBackgroundSchedule.initialDelayPointer,
        get: _getInitialDelay,
        set: _setInitialDelay,
      );

  static Duration _getInitialDelay(ZfaBackgroundSchedule root) =>
      root.initialDelay;

  static ZfaBackgroundSchedule _setInitialDelay(
    ZfaBackgroundSchedule root,
    Duration value,
  ) => root.copyWith(initialDelay: value);

  ZorphyLens<ZfaBackgroundSchedule, bool> get requiresNetwork =>
      const ZorphyLens<ZfaBackgroundSchedule, bool>(
        path: ZfaBackgroundSchedule.requiresNetworkPointer,
        get: _getRequiresNetwork,
        set: _setRequiresNetwork,
      );

  static bool _getRequiresNetwork(ZfaBackgroundSchedule root) =>
      root.requiresNetwork;

  static ZfaBackgroundSchedule _setRequiresNetwork(
    ZfaBackgroundSchedule root,
    bool value,
  ) => root.copyWith(requiresNetwork: value);

  ZorphyLens<ZfaBackgroundSchedule, bool> get requiresUnmetered =>
      const ZorphyLens<ZfaBackgroundSchedule, bool>(
        path: ZfaBackgroundSchedule.requiresUnmeteredPointer,
        get: _getRequiresUnmetered,
        set: _setRequiresUnmetered,
      );

  static bool _getRequiresUnmetered(ZfaBackgroundSchedule root) =>
      root.requiresUnmetered;

  static ZfaBackgroundSchedule _setRequiresUnmetered(
    ZfaBackgroundSchedule root,
    bool value,
  ) => root.copyWith(requiresUnmetered: value);

  ZorphyLens<ZfaBackgroundSchedule, bool> get requiresCharging =>
      const ZorphyLens<ZfaBackgroundSchedule, bool>(
        path: ZfaBackgroundSchedule.requiresChargingPointer,
        get: _getRequiresCharging,
        set: _setRequiresCharging,
      );

  static bool _getRequiresCharging(ZfaBackgroundSchedule root) =>
      root.requiresCharging;

  static ZfaBackgroundSchedule _setRequiresCharging(
    ZfaBackgroundSchedule root,
    bool value,
  ) => root.copyWith(requiresCharging: value);

  ZorphyLens<ZfaBackgroundSchedule, ZfaBackgroundBackoffPolicy>
  get backoffPolicy =>
      const ZorphyLens<ZfaBackgroundSchedule, ZfaBackgroundBackoffPolicy>(
        path: ZfaBackgroundSchedule.backoffPolicyPointer,
        get: _getBackoffPolicy,
        set: _setBackoffPolicy,
      );

  static ZfaBackgroundBackoffPolicy _getBackoffPolicy(
    ZfaBackgroundSchedule root,
  ) => root.backoffPolicy;

  static ZfaBackgroundSchedule _setBackoffPolicy(
    ZfaBackgroundSchedule root,
    ZfaBackgroundBackoffPolicy value,
  ) => root.copyWith(backoffPolicy: value);
}

/// Typed field descriptors over [ZfaBackgroundSchedule] — one
/// `ZorphyField` per payload field, inherited fields
/// included (issue #247).
///
/// Query with the predicate methods, sort with `asc` /
/// `desc`, resolve wire pointers through
/// `ZfaBackgroundScheduleFields.all`.
abstract final class ZfaBackgroundScheduleFields {
  static const ZorphyField<ZfaBackgroundSchedule, String> id =
      ZorphyField<ZfaBackgroundSchedule, String>(
        name: 'id',
        jsonKey: 'id',
        pointer: ZfaBackgroundSchedule.idPointer,
        get: _getId,
        set: _setId,
      );

  static const ZorphyField<ZfaBackgroundSchedule, String> taskName =
      ZorphyField<ZfaBackgroundSchedule, String>(
        name: 'taskName',
        jsonKey: 'taskName',
        pointer: ZfaBackgroundSchedule.taskNamePointer,
        get: _getTaskName,
        set: _setTaskName,
      );

  static const ZorphyField<ZfaBackgroundSchedule, Duration> interval =
      ZorphyField<ZfaBackgroundSchedule, Duration>(
        name: 'interval',
        jsonKey: 'interval',
        pointer: ZfaBackgroundSchedule.intervalPointer,
        get: _getInterval,
        set: _setInterval,
      );

  static const ZorphyField<ZfaBackgroundSchedule, Duration> initialDelay =
      ZorphyField<ZfaBackgroundSchedule, Duration>(
        name: 'initialDelay',
        jsonKey: 'initialDelay',
        pointer: ZfaBackgroundSchedule.initialDelayPointer,
        get: _getInitialDelay,
        set: _setInitialDelay,
      );

  static const ZorphyField<ZfaBackgroundSchedule, bool> requiresNetwork =
      ZorphyField<ZfaBackgroundSchedule, bool>(
        name: 'requiresNetwork',
        jsonKey: 'requiresNetwork',
        pointer: ZfaBackgroundSchedule.requiresNetworkPointer,
        get: _getRequiresNetwork,
        set: _setRequiresNetwork,
      );

  static const ZorphyField<ZfaBackgroundSchedule, bool> requiresUnmetered =
      ZorphyField<ZfaBackgroundSchedule, bool>(
        name: 'requiresUnmetered',
        jsonKey: 'requiresUnmetered',
        pointer: ZfaBackgroundSchedule.requiresUnmeteredPointer,
        get: _getRequiresUnmetered,
        set: _setRequiresUnmetered,
      );

  static const ZorphyField<ZfaBackgroundSchedule, bool> requiresCharging =
      ZorphyField<ZfaBackgroundSchedule, bool>(
        name: 'requiresCharging',
        jsonKey: 'requiresCharging',
        pointer: ZfaBackgroundSchedule.requiresChargingPointer,
        get: _getRequiresCharging,
        set: _setRequiresCharging,
      );

  static const ZorphyField<ZfaBackgroundSchedule, ZfaBackgroundBackoffPolicy>
  backoffPolicy =
      ZorphyField<ZfaBackgroundSchedule, ZfaBackgroundBackoffPolicy>(
        name: 'backoffPolicy',
        jsonKey: 'backoffPolicy',
        pointer: ZfaBackgroundSchedule.backoffPolicyPointer,
        get: _getBackoffPolicy,
        set: _setBackoffPolicy,
      );

  static final List<ZorphyField<ZfaBackgroundSchedule, Object?>> all =
      List.unmodifiable([
        id.asObject,
        taskName.asObject,
        interval.asObject,
        initialDelay.asObject,
        requiresNetwork.asObject,
        requiresUnmetered.asObject,
        requiresCharging.asObject,
        backoffPolicy.asObject,
      ]);

  static String _getId(ZfaBackgroundSchedule root) => root.id;

  static ZfaBackgroundSchedule _setId(
    ZfaBackgroundSchedule root,
    String value,
  ) => root.copyWith(id: value);

  static String _getTaskName(ZfaBackgroundSchedule root) => root.taskName;

  static ZfaBackgroundSchedule _setTaskName(
    ZfaBackgroundSchedule root,
    String value,
  ) => root.copyWith(taskName: value);

  static Duration _getInterval(ZfaBackgroundSchedule root) => root.interval;

  static ZfaBackgroundSchedule _setInterval(
    ZfaBackgroundSchedule root,
    Duration value,
  ) => root.copyWith(interval: value);

  static Duration _getInitialDelay(ZfaBackgroundSchedule root) =>
      root.initialDelay;

  static ZfaBackgroundSchedule _setInitialDelay(
    ZfaBackgroundSchedule root,
    Duration value,
  ) => root.copyWith(initialDelay: value);

  static bool _getRequiresNetwork(ZfaBackgroundSchedule root) =>
      root.requiresNetwork;

  static ZfaBackgroundSchedule _setRequiresNetwork(
    ZfaBackgroundSchedule root,
    bool value,
  ) => root.copyWith(requiresNetwork: value);

  static bool _getRequiresUnmetered(ZfaBackgroundSchedule root) =>
      root.requiresUnmetered;

  static ZfaBackgroundSchedule _setRequiresUnmetered(
    ZfaBackgroundSchedule root,
    bool value,
  ) => root.copyWith(requiresUnmetered: value);

  static bool _getRequiresCharging(ZfaBackgroundSchedule root) =>
      root.requiresCharging;

  static ZfaBackgroundSchedule _setRequiresCharging(
    ZfaBackgroundSchedule root,
    bool value,
  ) => root.copyWith(requiresCharging: value);

  static ZfaBackgroundBackoffPolicy _getBackoffPolicy(
    ZfaBackgroundSchedule root,
  ) => root.backoffPolicy;

  static ZfaBackgroundSchedule _setBackoffPolicy(
    ZfaBackgroundSchedule root,
    ZfaBackgroundBackoffPolicy value,
  ) => root.copyWith(backoffPolicy: value);
}

/// The reflection-free value descriptor for [ZfaBackgroundSchedule] (arrrrny/zorphy#1167).
final class _ZfaBackgroundScheduleDescriptor
    implements ZorphyValueDescriptor<ZfaBackgroundSchedule> {
  const _ZfaBackgroundScheduleDescriptor._();

  static final List<ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>>
  _descriptorAllFields = [
    (ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
      'id',
      (entity) => entity.id,
      (entity, value) => entity.copyWith(id: value as String),
    )),
    (ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
      'taskName',
      (entity) => entity.taskName,
      (entity, value) => entity.copyWith(taskName: value as String),
    )),
    (ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
      'interval',
      (entity) => entity.interval,
      (entity, value) => entity.copyWith(interval: value as Duration),
    )),
    (ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
      'initialDelay',
      (entity) => entity.initialDelay,
      (entity, value) => entity.copyWith(initialDelay: value as Duration),
    )),
    (ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
      'requiresNetwork',
      (entity) => entity.requiresNetwork,
      (entity, value) => entity.copyWith(requiresNetwork: value as bool),
    )),
    (ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
      'requiresUnmetered',
      (entity) => entity.requiresUnmetered,
      (entity, value) => entity.copyWith(requiresUnmetered: value as bool),
    )),
    (ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
      'requiresCharging',
      (entity) => entity.requiresCharging,
      (entity, value) => entity.copyWith(requiresCharging: value as bool),
    )),
    (ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
      'backoffPolicy',
      (entity) => entity.backoffPolicy,
      (entity, value) =>
          entity.copyWith(backoffPolicy: value as ZfaBackgroundBackoffPolicy),
    )),
  ];

  static final List<String> _descriptorPointers = [
    ZfaBackgroundSchedule.idPointer,
    ZfaBackgroundSchedule.taskNamePointer,
    ZfaBackgroundSchedule.intervalPointer,
    ZfaBackgroundSchedule.initialDelayPointer,
    ZfaBackgroundSchedule.requiresNetworkPointer,
    ZfaBackgroundSchedule.requiresUnmeteredPointer,
    ZfaBackgroundSchedule.requiresChargingPointer,
    ZfaBackgroundSchedule.backoffPolicyPointer,
  ];

  static final List<String> _descriptorWirePointers = [
    ZfaBackgroundSchedule.idPointer,
    ZfaBackgroundSchedule.taskNamePointer,
    ZfaBackgroundSchedule.intervalPointer,
    ZfaBackgroundSchedule.initialDelayPointer,
    ZfaBackgroundSchedule.requiresNetworkPointer,
    ZfaBackgroundSchedule.requiresUnmeteredPointer,
    ZfaBackgroundSchedule.requiresChargingPointer,
    ZfaBackgroundSchedule.backoffPolicyPointer,
  ];

  String get typeName {
    return 'ZfaBackgroundSchedule';
  }

  List<ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>> get fields {
    return [
      ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
        'id',
        (entity) => entity.id,
        (entity, value) => entity.copyWith(id: value as String),
      ),
      ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
        'taskName',
        (entity) => entity.taskName,
        (entity, value) => entity.copyWith(taskName: value as String),
      ),
      ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
        'interval',
        (entity) => entity.interval,
        (entity, value) => entity.copyWith(interval: value as Duration),
      ),
      ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
        'initialDelay',
        (entity) => entity.initialDelay,
        (entity, value) => entity.copyWith(initialDelay: value as Duration),
      ),
      ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
        'requiresNetwork',
        (entity) => entity.requiresNetwork,
        (entity, value) => entity.copyWith(requiresNetwork: value as bool),
      ),
      ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
        'requiresUnmetered',
        (entity) => entity.requiresUnmetered,
        (entity, value) => entity.copyWith(requiresUnmetered: value as bool),
      ),
      ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
        'requiresCharging',
        (entity) => entity.requiresCharging,
        (entity, value) => entity.copyWith(requiresCharging: value as bool),
      ),
      ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>(
        'backoffPolicy',
        (entity) => entity.backoffPolicy,
        (entity, value) =>
            entity.copyWith(backoffPolicy: value as ZfaBackgroundBackoffPolicy),
      ),
    ];
  }

  Map<String, Object?> toWire(ZfaBackgroundSchedule entity) {
    return entity.toWire();
  }

  ZorphyBoundaryResult<ZfaBackgroundSchedule> fromWire(
    Map<String, Object?> raw, {
    ZorphyWireMode mode = ZorphyWireMode.tolerant,
  }) {
    return ZfaBackgroundSchedule.fromWire(raw, mode: mode);
  }

  ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>? fieldByPath(
    String jsonPointer,
  ) {
    return _descriptorByPointer(jsonPointer);
  }

  static ZorphyDescriptorField<ZfaBackgroundSchedule, Object?>?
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
