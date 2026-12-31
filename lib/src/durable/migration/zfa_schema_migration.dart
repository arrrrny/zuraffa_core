import 'package:meta/meta.dart';

import '../../runtime/failure/app_failure.dart';
import '../../runtime/failure/result.dart';

/// The deepest nesting [_deepCopyValue] descends into before rejecting a
/// structure. A record nested past this bound is rejected rather than recursed
/// into, so a pathologically deep (but acyclic) record fails as a typed error
/// instead of risking a stack overflow.
const int _maxDeepCopyDepth = 64;

/// Deep-copies [source]'s nested `Map` and `List` values, so a migration step
/// that edits them in place cannot corrupt the caller's record.
///
/// Non-container leaves are shared unchanged (they are immutable by the time a
/// step observes them); every nested container is rebuilt with
/// [_deepCopyValue], which also rejects ancestor cycles and excessive depth.
Map<String, Object?> _deepCopyMap(Map<String, Object?> source) =>
    _deepCopyValue(source) as Map<String, Object?>;

/// Deep-copies [value], rebuilding every nested `Map` and `List` and returning
/// every other value unchanged.
///
/// A container that is already being copied (an ancestor cycle) or nested
/// deeper than [_maxDeepCopyDepth] throws an [ArgumentError] instead of
/// recursing until the stack overflows, so a cyclic or pathologically deep
/// structure fails the migration as a typed error rather than crashing it.
Object? _deepCopyValue(
  Object? value, {
  Set<Object?>? ancestors,
  int depth = 0,
}) {
  if (depth > _maxDeepCopyDepth) {
    throw ArgumentError.value(
      value,
      'value',
      'nested deeper than $_maxDeepCopyDepth levels',
    );
  }
  if (value is Map) {
    if (ancestors?.contains(value) ?? false) {
      throw ArgumentError.value(
        value,
        'value',
        'cyclic map/list structure cannot be deep-copied',
      );
    }
    final next = <Object?>{value};
    if (ancestors != null) next.addAll(ancestors);
    if (value is Map<String, Object?>) {
      return <String, Object?>{
        for (final entry in value.entries)
          entry.key: _deepCopyValue(
            entry.value,
            ancestors: next,
            depth: depth + 1,
          ),
      };
    }
    return <Object?, Object?>{
      for (final entry in value.entries)
        entry.key: _deepCopyValue(
          entry.value,
          ancestors: next,
          depth: depth + 1,
        ),
    };
  }
  if (value is List) {
    if (ancestors?.contains(value) ?? false) {
      throw ArgumentError.value(
        value,
        'value',
        'cyclic map/list structure cannot be deep-copied',
      );
    }
    final next = <Object?>{value};
    if (ancestors != null) next.addAll(ancestors);
    return <Object?>[
      for (final item in value)
        _deepCopyValue(item, ancestors: next, depth: depth + 1),
    ];
  }
  return value;
}

/// One ordered step in a durable store's schema-migration chain (issue #345).
///
/// A step reads a record persisted under [fromVersion] and answers the same
/// record expressed under [toVersion]. Steps are pure rewrites of one record:
/// they never touch the store, so the [ZfaSchemaMigrationPlan] that orders them
/// can run the whole chain before anything is written back.
@immutable
final class ZfaSchemaMigration {
  /// Creates a step migrating [fromVersion] records to [toVersion].
  ///
  /// [toVersion] must be strictly greater than [fromVersion]: a step that
  /// stays on the same version is a no-op, and one that goes backwards is a
  /// downgrade the store never performs.
  ZfaSchemaMigration({
    required this.fromVersion,
    required this.toVersion,
    required this.migrate,
  }) {
    if (toVersion <= fromVersion) {
      throw ArgumentError.value(
        toVersion,
        'toVersion',
        'must be greater than fromVersion ($fromVersion)',
      );
    }
  }

  /// The schema version this step reads.
  final int fromVersion;

  /// The schema version this step produces.
  final int toVersion;

  /// Rewrites one persisted record from [fromVersion] to [toVersion].
  ///
  /// The map handed to it is a fresh mutable copy, so a step that edits it in
  /// place cannot corrupt the caller's record.
  final Map<String, Object?> Function(Map<String, Object?> record) migrate;
}

/// An ordered, gap-free migration chain for one durable store (issue #345).
///
/// The plan is the store-level contract the lazy per-record wire upcasting of
/// [ZfaStore.decode] never had: it names a `schemaVersion` for the store, keeps
/// the steps between versions ordered and contiguous, and applies them as one
/// unit. A record is migrated through every step between its persisted version
/// and [latestVersion]; if any step throws, nothing is returned and the input
/// record is untouched, so a caller can never persist a half-migrated row.
///
/// ```dart
/// final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
///   ZfaSchemaMigration(fromVersion: 1, toVersion: 2, migrate: addOwnerField),
///   ZfaSchemaMigration(fromVersion: 2, toVersion: 3, migrate: renameTitle),
/// ]);
/// final migrated = plan.migrate(stored, fromVersion: 1);
/// ```
///
/// A migrated record is stamped with `schemaVersion: <target>`, the same key
/// [ZfaStore.decode] reads, so a migrated payload can be handed straight to the
/// decode seam without being migrated a second time.
final class ZfaSchemaMigrationPlan {
  /// Orders [steps] by version, rejecting a chain with a gap, an overlap or a
  /// duplicate version.
  ///
  /// The steps may be supplied in any order; the plan sorts them. An empty
  /// chain is legal and describes a store that has never changed schema:
  /// [baseVersion] and [latestVersion] are both `0`.
  ZfaSchemaMigrationPlan(Iterable<ZfaSchemaMigration> steps)
    : _steps = List<ZfaSchemaMigration>.unmodifiable(
        steps.toList()..sort((a, b) => a.fromVersion.compareTo(b.fromVersion)),
      ) {
    for (var index = 1; index < _steps.length; index++) {
      final previous = _steps[index - 1];
      final current = _steps[index];
      if (current.fromVersion != previous.toVersion) {
        throw ArgumentError.value(
          current.fromVersion,
          'steps',
          'must form one contiguous chain: step ${index + 1} starts at '
              '${current.fromVersion} but step $index ends at '
              '${previous.toVersion}',
        );
      }
    }
  }

  final List<ZfaSchemaMigration> _steps;

  /// The steps in ascending version order.
  List<ZfaSchemaMigration> get steps => _steps;

  /// The oldest schema version this plan can migrate from (the first step's
  /// [ZfaSchemaMigration.fromVersion], or `0` for an empty plan).
  int get baseVersion => _steps.isEmpty ? 0 : _steps.first.fromVersion;

  /// The schema version this plan migrates to (the last step's
  /// [ZfaSchemaMigration.toVersion], or `0` for an empty plan).
  int get latestVersion => _steps.isEmpty ? 0 : _steps.last.toVersion;

  /// Whether this plan holds no steps, so every record is already current.
  bool get isEmpty => _steps.isEmpty;

  /// The step migrating [version] records, or `null` when none does.
  ZfaSchemaMigration? stepFrom(int version) {
    for (final step in _steps) {
      if (step.fromVersion == version) return step;
    }
    return null;
  }

  /// Migrates [record] from [fromVersion] to [latestVersion] as one unit.
  ///
  /// Answers [Ok] carrying the migrated record stamped with
  /// `schemaVersion: latestVersion`, or an [Err] carrying a [StorageFailure]
  /// when [fromVersion] has no migration path (older than [baseVersion], newer
  /// than [latestVersion]) or when a step throws. A failed migration returns no
  /// value and leaves [record] untouched: the steps run on copies, so the
  /// caller cannot observe a partial chain.
  Result<Map<String, Object?>, AppFailure> migrate(
    Map<String, Object?> record, {
    required int fromVersion,
  }) {
    final latest = latestVersion;
    if (fromVersion > latest) {
      return Result<Map<String, Object?>, AppFailure>.err(
        StorageFailure.fromTrusted(
          code: 'schema_version_unsupported',
          isRetryable: false,
          message:
              'Record schemaVersion $fromVersion is newer than the store '
              'schema $latest',
        ),
      );
    }
    if (fromVersion < baseVersion) {
      return Result<Map<String, Object?>, AppFailure>.err(
        StorageFailure.fromTrusted(
          code: 'schema_migration_missing',
          isRetryable: false,
          message:
              'No migration path from schemaVersion $fromVersion: the plan '
              'starts at $baseVersion',
        ),
      );
    }
    var current = _deepCopyMap(record);
    var version = fromVersion;
    while (version < latest) {
      final step = stepFrom(version);
      // A gap-free chain guarantees a step for every version below `latest`;
      // this guard keeps a corrupt chain a typed failure, never a hang.
      if (step == null) {
        return Result<Map<String, Object?>, AppFailure>.err(
          StorageFailure.fromTrusted(
            code: 'schema_migration_missing',
            isRetryable: false,
            message: 'No migration step from schemaVersion $version',
          ),
        );
      }
      try {
        current = _deepCopyMap(step.migrate(current));
      } on Object catch (error, stackTrace) {
        final logged = AppFailure.from(error, stackTrace);
        return Result<Map<String, Object?>, AppFailure>.err(
          StorageFailure.fromTrusted(
            code: 'schema_migration_failed',
            isRetryable: false,
            message:
                'Migration $version -> ${step.toVersion} failed: ${logged.message}',
          ),
        );
      }
      version = step.toVersion;
    }
    current['schemaVersion'] = latest;
    return Result<Map<String, Object?>, AppFailure>.ok(current);
  }

  /// Migrates every record of [records] from [fromVersion], all or nothing.
  ///
  /// A negative [fromVersion] is rejected up front — even for an empty batch,
  /// which would otherwise answer Ok([]) — with a typed non-retryable
  /// [StorageFailure]. A single failing record fails the whole batch: no
  /// partial list is returned, so a store never persists half of a migration
  /// pass.
  Result<List<Map<String, Object?>>, AppFailure> migrateAll(
    Iterable<Map<String, Object?>> records, {
    required int fromVersion,
  }) {
    if (fromVersion < 0) {
      return Result<List<Map<String, Object?>>, AppFailure>.err(
        StorageFailure.fromTrusted(
          code: 'schema_version_negative',
          isRetryable: false,
          message: 'fromVersion must be non-negative (received $fromVersion)',
        ),
      );
    }
    final migrated = <Map<String, Object?>>[];
    for (final record in records) {
      final result = migrate(record, fromVersion: fromVersion);
      if (result.isErr) {
        return Result<List<Map<String, Object?>>, AppFailure>.err(
          result.errorOrNull!,
        );
      }
      migrated.add(result.valueOrNull!);
    }
    return Result<List<Map<String, Object?>>, AppFailure>.ok(
      List<Map<String, Object?>>.unmodifiable(migrated),
    );
  }
}
