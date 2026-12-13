import 'package:test/test.dart';
import 'package:zorphy/zorphy.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/idempotency/zfa_idempotency_store.dart';
import 'package:zuraffa_core/src/durable/sync/zfa_sync_outbox.dart';
import 'package:zuraffa_core/src/durable/task/zfa_task_checkpoint.dart';
import 'package:zuraffa_core/src/durable/wal/zfa_wal_journal.dart';

/// The kill set for the durable archetypes `release/dev.7` ships
/// (`ZfaIdempotencyRecord`, `ZfaTaskRecord`, `ZfaTaskCheckpoint`,
/// `ZfaOutboxEntry`): their generated wire surface had 100% LINE coverage but no
/// assertions on the values the codec produces, so every JSON-Pointer literal
/// (`path:`, the `resolvePath` cases, the `Fields` registry), every decode
/// branch, the depth guard, the strict-mode rejection and the mock-seeder
/// constants survived the mutation sweep.
///
/// One table drives the same nine checks per archetype — the wire surface is one
/// contract (AGENTS.md rule 6), so a capability asserted for one record is
/// asserted for all of them. Only the truly equivalent mutants are excluded in
/// `mutation-scope.xml` (the dead map-entry pointer, the symmetric
/// `ZorphyCollections.equals` argument swap).
typedef _Probe = ({bool isOk, List<FieldViolation> violations});

typedef _Decode = _Probe Function(
  Map<String, Object?> raw, {
  int depth,
  int maxDepth,
  ZorphyWireMode mode,
});

/// One generated `@ZorphyValue` record's surface, as closures over its own
/// static members (the concrete class is the public surface; nothing reflective
/// is used).
final class _Archetype {
  const _Archetype({
    required this.label,
    required this.pointers,
    required this.lensPaths,
    required this.resolve,
    required this.wireOf,
    required this.decode,
    required this.requiredPointers,
    this.defaultedPointers = const <String, Object?>{},
    required this.invalidByPointer,
    required this.toWireOf,
    required this.copyWithNoArgs,
    required this.copyWithChanged,
    required this.seedPins,
    required this.fieldPointers,
    required this.mapFields,
    required this.encodeAt,
    required this.seederList,
  });

  final String label;

  /// `Fields.all` order, which is the declaration order.
  final List<String> pointers;

  final List<String> lensPaths;

  /// The `pointer:` literals `Fields.all` carries — a THIRD copy of the
  /// declaration order beside the lenses and `resolvePath`, and the one the
  /// wire matrix otherwise never reads.
  final List<String> Function() fieldPointers;

  /// Wire keys of the fields whose value type is a map: the only ones with a
  /// per-entry decode loop, and so the only ones whose null-vs-absent arms are
  /// observable.
  final List<String> mapFields;

  /// `toWire` at an explicit depth, so the ENCODE-side guard is reachable (the
  /// decode-side one is [decode]'s `depth` argument).
  final Map<String, Object?> Function(int depth) encodeAt;

  /// The mock seeder's `list({int count = 10})`: `null` means "call it with no
  /// argument", which is the only way its default is observable.
  final int Function({int? count}) seederList;

  final String? Function(String pointer) resolve;
  final Map<String, Object?> Function(int seed) wireOf;
  final _Decode decode;

  /// Pointers a decode must reject when the key is absent.
  final List<String> requiredPointers;

  /// Pointer -> the default the archetype DECLARES for that field, so an
  /// absent key decodes to it instead of violating.
  ///
  /// zorphy >= 3.6.2 keeps a declared constructor default through the wire
  /// decode (#1018/#1022), so these pointers are deliberately NOT in
  /// [requiredPointers]: the contract is "absent takes the declared default",
  /// and this table is what pins that value per field.
  final Map<String, Object?> defaultedPointers;

  /// Pointer -> a value of the wrong type for that field.
  final Map<String, Object?> invalidByPointer;

  final Object Function() copyWithNoArgs;
  final Object Function() copyWithChanged;

  /// Decodes [raw] and re-encodes it, so the round-trip is asserted per type.
  final Map<String, Object?> Function(Map<String, Object?> raw) toWireOf;

  /// (wire key, seed, value) pins for the mock seeder's constants.
  final List<(String, int, Object?)> seedPins;
}

_Probe _probe(ZorphyBoundaryResult<Object?> result) {
  final errors = result is BoundaryErr<Object?>
      ? result.violations
      : const <FieldViolation>[];
  return (isOk: result.isOk, violations: errors);
}

void _runArchetype(_Archetype spec) {
  group('${spec.label} (ZFA010 archetype)', () {
    FieldViolation singleViolation(Map<String, Object?> raw) {
      final probe = spec.decode(raw);
      expect(probe.isOk, isFalse, reason: 'expected the decode to fail');
      expect(probe.violations, hasLength(1), reason: '${probe.violations}');
      return probe.violations.single;
    }

    test('every field round-trips through its pointer and lens path', () {
      // One loop over the registry kills every JSON-Pointer literal the codec
      // carries: the `Fields` entries, the `lenses` paths and the `resolvePath`
      // cases must all agree with the declaration order.
      expect(spec.pointers, hasLength(greaterThan(0)));
      expect(spec.fieldPointers(), spec.pointers, reason: 'Fields.all');
      for (var i = 0; i < spec.pointers.length; i++) {
        final pointer = spec.pointers[i];
        expect(spec.lensPaths[i], pointer, reason: '$pointer lens');
        expect(spec.resolve(pointer), pointer, reason: '$pointer resolve');
      }
      expect(spec.resolve('/not-a-field'), isNull);
      expect(spec.resolve(''), isNull);
      expect(spec.resolve('no-leading-slash'), isNull);
    });

    test('toWire shape and round-trip', () {
      final wire = spec.wireOf(0);
      expect(spec.decode(wire).isOk, isTrue);
      // Re-encoding a decoded record reproduces the wire map exactly.
      expect(spec.toWireOf(wire), wire);
      expect(spec.copyWithNoArgs().toString(), startsWith('${spec.label}('));
      // Nullable fields are only emitted when they carry a value; a field with
      // a declared default is always emitted (it decodes to that default).
      final absent = Map<String, Object?>.of(wire)
        ..removeWhere((key, _) => !spec.requiredPointers.contains('/$key'));
      expect(spec.decode(absent).isOk, isTrue);
      expect(
        spec.toWireOf(absent).keys,
        everyElement(
          isIn({
            ...absent.keys,
            for (final pointer in spec.defaultedPointers.keys)
              pointer.substring(1),
          }),
        ),
      );
    });

    test('a missing required field reports its pointer as null', () {
      for (final pointer in spec.requiredPointers) {
        final v = singleViolation(
          Map<String, Object?>.of(spec.wireOf(0))..remove(pointer.substring(1)),
        );
        expect(v.path, pointer, reason: pointer);
        expect(v.actual, 'null', reason: pointer);
      }
    });

    test('a declared default is what an absent key decodes to', () {
      for (final entry in spec.defaultedPointers.entries) {
        final pointer = entry.key;
        final absent = Map<String, Object?>.of(spec.wireOf(0))
          ..remove(pointer.substring(1));
        expect(
          spec.decode(absent).isOk,
          isTrue,
          reason: '$pointer is defaulted, so its absence is legal',
        );
        expect(
          spec.toWireOf(absent)[pointer.substring(1)],
          entry.value,
          reason: '$pointer keeps the default it declares',
        );
      }
    });

    test('field coercion reports each pointer', () {
      for (final entry in spec.invalidByPointer.entries) {
        final v = singleViolation(
          Map<String, Object?>.of(spec.wireOf(0))
            ..[entry.key.substring(1)] = entry.value,
        );
        expect(v.path, entry.key, reason: entry.key);
      }
    });

    test('a long wrong-type value is clipped, not thrown', () {
      // A 65-character STRING fed to a non-string field (an int, an enum or a
      // map — the entries whose probe value is itself a String): the
      // description keeps the first 60 characters plus the ellipsis, and a clip
      // that reached past the start of the value would throw instead of
      // reporting.
      final pointer = spec.invalidByPointer.entries
          .firstWhere((entry) => entry.value is String)
          .key;
      final v = singleViolation(
        Map<String, Object?>.of(spec.wireOf(0))
          ..[pointer.substring(1)] = 'x' * 65,
      );
      expect(v.path, pointer);
      expect(v.actual, endsWith('")'));
      expect(v.actual, contains('\u{2026}'));
    });

    test('schemaVersion envelope', () {
      final base = Map<String, Object?>.of(spec.wireOf(0));
      final notInt = singleViolation({...base, 'schemaVersion': '1'});
      expect(notInt.path, '/schemaVersion');
      expect(notInt.expected, 'int');
      final tooNew = singleViolation({...base, 'schemaVersion': 2});
      expect(tooNew.path, '/schemaVersion');
      expect(tooNew.expected, 'int <= 1');
      expect(spec.decode({...base, 'schemaVersion': 0}).isOk, isTrue);
      expect(
        spec.decode({
          ...base,
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('depth guards', () {
      final base = Map<String, Object?>.of(spec.wireOf(0));
      final guard = spec.decode(base, depth: 65, maxDepth: 64);
      expect(guard.isOk, isFalse);
      final violation = guard.violations.single;
      expect(violation.path, '');
      expect(violation.expected, 'depth <= 64');
      expect(violation.actual, 'depth 65');
      expect(violation.code, 'max_depth_exceeded');
      expect(spec.decode(base, depth: 64).isOk, isTrue);
    });

    test('strict rejects an undeclared key, tolerant ignores it', () {
      final wire = Map<String, Object?>.of(spec.wireOf(0))..['surprise'] = 1;
      final probe = spec.decode(wire, mode: ZorphyWireMode.strict);
      expect(probe.isOk, isFalse);
      expect(probe.violations.single.path, '/surprise');
      expect(probe.violations.single.code, 'unknown_field');
      expect(spec.decode(wire).isOk, isTrue);
    });

    test('copyWith keeps and replaces', () {
      expect(spec.copyWithNoArgs(), spec.copyWithNoArgs());
      expect(spec.copyWithNoArgs().hashCode, spec.copyWithNoArgs().hashCode);
      expect(spec.copyWithChanged(), isNot(spec.copyWithNoArgs()));
    });

    test('mock seeder constants', () {
      for (final (key, seed, expected) in spec.seedPins) {
        expect(spec.wireOf(seed)[key], expected, reason: '$key seed $seed');
      }
    });

    test(
      'a map field keeps a null entry as a key and copies a non-null one',
      () {
        // The map fields are the only ones with a per-entry decode loop. A null
        // entry must survive as a key with a null value — it is a payload leaf,
        // not an absent field — and a non-null entry must be copied through, so
        // both arms of the loop are observable rather than only the empty-map
        // case the seeder produces.
        expect(spec.mapFields, isNotEmpty, reason: 'every archetype has a map');
        for (final field in spec.mapFields) {
          final wire = <String, Object?>{
            ...spec.wireOf(0),
            field: <String, Object?>{'absent': null, 'present': 7},
          };
          final decoded = spec.decode(wire);
          expect(decoded.isOk, isTrue, reason: field);
          expect(spec.toWireOf(wire)[field], <String, Object?>{
            'absent': null,
            'present': 7,
          }, reason: field);
        }
      },
    );

    test('toWire refuses a depth past its guard with the pinned message', () {
      // The encode-side guard spells both bounds out in its message (unlike the
      // decode-side one, which interpolates `$maxDepth`), so the literals are
      // only observable through the throw.
      expect(
        () => spec.encodeAt(65),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
                '${spec.label}',
          ),
        ),
      );
      expect(spec.encodeAt(64), isNotEmpty);
    });

    test('the mock seeder list defaults to ten records', () {
      expect(spec.seederList(), 10);
      expect(spec.seederList(count: 3), 3);
    });
  });
}

void main() {
  _runArchetype(
    _Archetype(
      label: 'ZfaIdempotencyRecord',
      pointers: const [
        '/requestId',
        '/ownerId',
        '/leaseExpiresAtMillis',
        '/status',
        '/replayPolicy',
        '/wireOutput',
        '/partialOutput',
        '/completedAtMillis',
      ],
      lensPaths: [
        ZfaIdempotencyRecord.lenses.requestId.path,
        ZfaIdempotencyRecord.lenses.ownerId.path,
        ZfaIdempotencyRecord.lenses.leaseExpiresAtMillis.path,
        ZfaIdempotencyRecord.lenses.status.path,
        ZfaIdempotencyRecord.lenses.replayPolicy.path,
        ZfaIdempotencyRecord.lenses.wireOutput.path,
        ZfaIdempotencyRecord.lenses.partialOutput.path,
        ZfaIdempotencyRecord.lenses.completedAtMillis.path,
      ],
      resolve: (pointer) => ZfaIdempotencyRecord.resolvePath(pointer)?.path,
      wireOf: (seed) =>
          ZfaIdempotencyRecordMockData.single(seed: seed).toWire(),
      decode:
          (raw, {depth = 0, maxDepth = 64, mode = ZorphyWireMode.tolerant}) =>
              _probe(
                ZfaIdempotencyRecord.fromWire(
                  raw,
                  depth: depth,
                  maxDepth: maxDepth,
                  mode: mode,
                ),
              ),
      requiredPointers: const [
        '/requestId',
        '/ownerId',
        '/leaseExpiresAtMillis',
        '/status',
        '/replayPolicy',
      ],
      invalidByPointer: const {
        '/requestId': 1,
        '/ownerId': 1,
        '/leaseExpiresAtMillis': 'x',
        '/status': 'bogus',
        '/replayPolicy': 'bogus',
        '/wireOutput': 'not-a-map',
        '/partialOutput': 'not-a-map',
        '/completedAtMillis': 'x',
      },
      toWireOf: (raw) =>
          ZfaIdempotencyRecord.fromWire(raw).valueOrNull!.toWire(),
      copyWithNoArgs: () => ZfaIdempotencyRecordMockData.single(),
      copyWithChanged: () =>
          ZfaIdempotencyRecordMockData.single().copyWith(ownerId: 'other'),
      seedPins: const [
        ('requestId', 1, 'requestid-1'),
        ('ownerId', 1, 'ownerid-1'),
        ('leaseExpiresAtMillis', 1, 428),
        ('completedAtMillis', 1, 397),
        ('leaseExpiresAtMillis', 0, 427),
      ],
      fieldPointers: () =>
          ZfaIdempotencyRecordFields.all.map((field) => field.pointer).toList(),
      mapFields: const ['wireOutput', 'partialOutput'],
      encodeAt: (depth) =>
          ZfaIdempotencyRecordMockData.single().toWire(depth: depth),
      seederList: ({int? count}) => count == null
          ? ZfaIdempotencyRecordMockData.list().length
          : ZfaIdempotencyRecordMockData.list(count: count).length,
    ),
  );

  _runArchetype(
    _Archetype(
      label: 'ZfaTaskRecord',
      pointers: const [
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/status',
        '/initialWireInput',
        '/ownerId',
        '/leaseExpiresAtMillis',
        '/parentId',
        '/childKey',
        '/attemptCount',
        '/nextAttemptAtMillis',
        '/lastFailure',
        '/createdAtMillis',
        '/updatedAtMillis',
      ],
      lensPaths: [
        ZfaTaskRecord.lenses.taskId.path,
        ZfaTaskRecord.lenses.taskName.path,
        ZfaTaskRecord.lenses.taskVersion.path,
        ZfaTaskRecord.lenses.status.path,
        ZfaTaskRecord.lenses.initialWireInput.path,
        ZfaTaskRecord.lenses.ownerId.path,
        ZfaTaskRecord.lenses.leaseExpiresAtMillis.path,
        ZfaTaskRecord.lenses.parentId.path,
        ZfaTaskRecord.lenses.childKey.path,
        ZfaTaskRecord.lenses.attemptCount.path,
        ZfaTaskRecord.lenses.nextAttemptAtMillis.path,
        ZfaTaskRecord.lenses.lastFailure.path,
        ZfaTaskRecord.lenses.createdAtMillis.path,
        ZfaTaskRecord.lenses.updatedAtMillis.path,
      ],
      resolve: (pointer) => ZfaTaskRecord.resolvePath(pointer)?.path,
      wireOf: (seed) => ZfaTaskRecordMockData.single(seed: seed).toWire(),
      decode:
          (raw, {depth = 0, maxDepth = 64, mode = ZorphyWireMode.tolerant}) =>
              _probe(
                ZfaTaskRecord.fromWire(
                  raw,
                  depth: depth,
                  maxDepth: maxDepth,
                  mode: mode,
                ),
              ),
      requiredPointers: const [
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/status',
        '/initialWireInput',
        '/ownerId',
        '/leaseExpiresAtMillis',
      ],
      defaultedPointers: const {
        '/attemptCount': 0,
        '/createdAtMillis': 0,
        '/updatedAtMillis': 0,
      },
      invalidByPointer: const {
        '/taskId': 1,
        '/taskName': 1,
        '/taskVersion': 'x',
        '/status': 'bogus',
        '/initialWireInput': 'not-a-map',
        '/ownerId': 1,
        '/leaseExpiresAtMillis': 'x',
        '/parentId': 1,
        '/childKey': 1,
        '/attemptCount': 'x',
        '/nextAttemptAtMillis': 'x',
        '/lastFailure': 'not-a-map',
        '/createdAtMillis': 'x',
        '/updatedAtMillis': 'x',
      },
      toWireOf: (raw) => ZfaTaskRecord.fromWire(raw).valueOrNull!.toWire(),
      copyWithNoArgs: () => ZfaTaskRecordMockData.single(),
      copyWithChanged: () =>
          ZfaTaskRecordMockData.single().copyWith(taskName: 'other'),
      seedPins: const [
        ('taskId', 1, 'taskid-1'),
        ('taskName', 1, 'taskname-1'),
        ('taskVersion', 1, 228),
        ('taskVersion', 0, 227),
      ],
      fieldPointers: () =>
          ZfaTaskRecordFields.all.map((field) => field.pointer).toList(),
      mapFields: const ['initialWireInput', 'lastFailure'],
      encodeAt: (depth) => ZfaTaskRecordMockData.single().toWire(depth: depth),
      seederList: ({int? count}) => count == null
          ? ZfaTaskRecordMockData.list().length
          : ZfaTaskRecordMockData.list(count: count).length,
    ),
  );

  _runArchetype(
    _Archetype(
      label: 'ZfaTaskCheckpoint',
      pointers: const [
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/phaseName',
        '/phaseIndex',
        '/status',
        '/wireInput',
        '/wireOutput',
        '/traceId',
      ],
      lensPaths: [
        ZfaTaskCheckpoint.lenses.taskId.path,
        ZfaTaskCheckpoint.lenses.taskName.path,
        ZfaTaskCheckpoint.lenses.taskVersion.path,
        ZfaTaskCheckpoint.lenses.phaseName.path,
        ZfaTaskCheckpoint.lenses.phaseIndex.path,
        ZfaTaskCheckpoint.lenses.status.path,
        ZfaTaskCheckpoint.lenses.wireInput.path,
        ZfaTaskCheckpoint.lenses.wireOutput.path,
        ZfaTaskCheckpoint.lenses.traceId.path,
      ],
      resolve: (pointer) => ZfaTaskCheckpoint.resolvePath(pointer)?.path,
      wireOf: (seed) => ZfaTaskCheckpointMockData.single(seed: seed).toWire(),
      decode:
          (raw, {depth = 0, maxDepth = 64, mode = ZorphyWireMode.tolerant}) =>
              _probe(
                ZfaTaskCheckpoint.fromWire(
                  raw,
                  depth: depth,
                  maxDepth: maxDepth,
                  mode: mode,
                ),
              ),
      requiredPointers: const [
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/phaseName',
        '/phaseIndex',
        '/status',
        '/wireInput',
      ],
      invalidByPointer: const {
        '/taskId': 1,
        '/taskName': 1,
        '/taskVersion': 'x',
        '/phaseName': 1,
        '/phaseIndex': 'x',
        '/status': 'bogus',
        '/wireInput': 'not-a-map',
        '/wireOutput': 'not-a-map',
        '/traceId': 1,
      },
      toWireOf: (raw) => ZfaTaskCheckpoint.fromWire(raw).valueOrNull!.toWire(),
      copyWithNoArgs: () => ZfaTaskCheckpointMockData.single(),
      copyWithChanged: () =>
          ZfaTaskCheckpointMockData.single().copyWith(phaseName: 'other'),
      seedPins: const [
        ('taskId', 1, 'taskid-1'),
        ('taskName', 1, 'taskname-1'),
        ('phaseName', 1, 'phasename-1'),
        ('traceId', 1, 'traceid-1'),
        ('taskVersion', 1, 228),
        ('phaseIndex', 1, 744),
      ],
      fieldPointers: () =>
          ZfaTaskCheckpointFields.all.map((field) => field.pointer).toList(),
      mapFields: const ['wireInput', 'wireOutput'],
      encodeAt: (depth) =>
          ZfaTaskCheckpointMockData.single().toWire(depth: depth),
      seederList: ({int? count}) => count == null
          ? ZfaTaskCheckpointMockData.list().length
          : ZfaTaskCheckpointMockData.list(count: count).length,
    ),
  );

  _runArchetype(
    _Archetype(
      label: 'ZfaOutboxEntry',
      pointers: const [
        '/entryId',
        '/entityType',
        '/entityKeyWire',
        '/requestId',
        '/patchWire',
        '/createdAtMillis',
        '/attemptCount',
        '/nextRetryAtMillis',
        '/lastError',
      ],
      lensPaths: [
        ZfaOutboxEntry.lenses.entryId.path,
        ZfaOutboxEntry.lenses.entityType.path,
        ZfaOutboxEntry.lenses.entityKeyWire.path,
        ZfaOutboxEntry.lenses.requestId.path,
        ZfaOutboxEntry.lenses.patchWire.path,
        ZfaOutboxEntry.lenses.createdAtMillis.path,
        ZfaOutboxEntry.lenses.attemptCount.path,
        ZfaOutboxEntry.lenses.nextRetryAtMillis.path,
        ZfaOutboxEntry.lenses.lastError.path,
      ],
      resolve: (pointer) => ZfaOutboxEntry.resolvePath(pointer)?.path,
      wireOf: (seed) => ZfaOutboxEntryMockData.single(seed: seed).toWire(),
      decode:
          (raw, {depth = 0, maxDepth = 64, mode = ZorphyWireMode.tolerant}) =>
              _probe(
                ZfaOutboxEntry.fromWire(
                  raw,
                  depth: depth,
                  maxDepth: maxDepth,
                  mode: mode,
                ),
              ),
      requiredPointers: const [
        '/entryId',
        '/entityType',
        '/entityKeyWire',
        '/requestId',
        '/patchWire',
        '/createdAtMillis',
      ],
      defaultedPointers: const {'/attemptCount': 0},
      invalidByPointer: const {
        '/entryId': 1,
        '/entityType': 1,
        '/entityKeyWire': 'not-a-map',
        '/requestId': 1,
        '/patchWire': 'not-a-map',
        '/createdAtMillis': 'x',
        '/attemptCount': 'x',
        '/nextRetryAtMillis': 'x',
        '/lastError': 1,
      },
      toWireOf: (raw) => ZfaOutboxEntry.fromWire(raw).valueOrNull!.toWire(),
      copyWithNoArgs: () => ZfaOutboxEntryMockData.single(),
      copyWithChanged: () =>
          ZfaOutboxEntryMockData.single().copyWith(entityType: 'other'),
      seedPins: const [
        ('entryId', 1, 'entryid-1'),
        ('entityType', 1, 'entitytype-1'),
        ('requestId', 1, 'requestid-1'),
        ('createdAtMillis', 1, 538),
        ('createdAtMillis', 0, 537),
        ('attemptCount', 1, 459),
        ('attemptCount', 0, 458),
        ('nextRetryAtMillis', 1, 271),
        ('lastError', 1, 'lasterror-1'),
      ],
      fieldPointers: () =>
          ZfaOutboxEntryFields.all.map((field) => field.pointer).toList(),
      mapFields: const ['entityKeyWire', 'patchWire'],
      encodeAt: (depth) => ZfaOutboxEntryMockData.single().toWire(depth: depth),
      seederList: ({int? count}) => count == null
          ? ZfaOutboxEntryMockData.list().length
          : ZfaOutboxEntryMockData.list(count: count).length,
    ),
  );

  _runArchetype(
    _Archetype(
      label: 'ZfaWalRecord',
      pointers: const [
        '/sequence',
        '/intentName',
        '/intentDigest',
        '/wirePayload',
        '/replaySafe',
        '/status',
      ],
      lensPaths: [
        ZfaWalRecord.lenses.sequence.path,
        ZfaWalRecord.lenses.intentName.path,
        ZfaWalRecord.lenses.intentDigest.path,
        ZfaWalRecord.lenses.wirePayload.path,
        ZfaWalRecord.lenses.replaySafe.path,
        ZfaWalRecord.lenses.status.path,
      ],
      resolve: (pointer) => ZfaWalRecord.resolvePath(pointer)?.path,
      wireOf: (seed) => ZfaWalRecordMockData.single(seed: seed).toWire(),
      decode:
          (raw, {depth = 0, maxDepth = 64, mode = ZorphyWireMode.tolerant}) =>
              _probe(
                ZfaWalRecord.fromWire(
                  raw,
                  depth: depth,
                  maxDepth: maxDepth,
                  mode: mode,
                ),
              ),
      requiredPointers: const [
        '/sequence',
        '/intentName',
        '/intentDigest',
        '/status',
      ],
      defaultedPointers: const {
        '/wirePayload': <String, Object?>{},
        '/replaySafe': false,
      },
      invalidByPointer: const {
        '/sequence': 'x',
        '/intentName': 1,
        '/intentDigest': 1,
        '/wirePayload': 'not-a-map',
        '/replaySafe': 'yes',
        '/status': 'bogus',
      },
      toWireOf: (raw) => ZfaWalRecord.fromWire(raw).valueOrNull!.toWire(),
      copyWithNoArgs: () => ZfaWalRecordMockData.single(),
      copyWithChanged: () =>
          ZfaWalRecordMockData.single().copyWith(intentName: 'other'),
      seedPins: const [
        ('sequence', 0, 337),
        ('sequence', 1, 338),
        ('intentName', 1, 'intentname-1'),
        ('intentDigest', 1, 'intentdigest-1'),
        ('replaySafe', 0, true),
        ('replaySafe', 1, false),
        ('status', 0, 'pending'),
        ('status', 1, 'committed'),
      ],
      fieldPointers: () =>
          ZfaWalRecordFields.all.map((field) => field.pointer).toList(),
      mapFields: const ['wirePayload'],
      encodeAt: (depth) => ZfaWalRecordMockData.single().toWire(depth: depth),
      seederList: ({int? count}) => count == null
          ? ZfaWalRecordMockData.list().length
          : ZfaWalRecordMockData.list(count: count).length,
    ),
  );

  group('ZfaWalRecord (ZFA010 archetype)', () {
    Map<String, Object?> wire(Map<String, Object?> extra) => <String, Object?>{
      'sequence': 0,
      'intentName': 'n',
      'intentDigest': 'd',
      'wirePayload': const <String, Object?>{},
      'replaySafe': false,
      'status': 'pending',
      ...extra,
    };

    test('wirePayload keeps null and non-null entry values', () {
      // The map field is the only wire field with a per-entry decode: a null
      // entry must survive as a key with a null value (it is a payload leaf,
      // not an absent field), and a non-null entry must be copied through.
      final decoded = ZfaWalRecord.fromWire(
        wire({
          'wirePayload': <String, Object?>{'a': null, 'b': 7},
        }),
      ).valueOrNull;
      expect(decoded?.wirePayload, {'a': null, 'b': 7});
    });

    test('a wirePayload that is not a map reports the field pointer', () {
      final probe = _probe(
        ZfaWalRecord.fromWire(wire({'wirePayload': 'not-a-map'})),
      );
      expect(probe.isOk, isFalse);
      expect(probe.violations.single.path, '/wirePayload');
      expect(probe.violations.single.expected, 'Map<String, Object?>');
    });

    test('hashCode combines the fields in declaration order', () {
      // `Object.hashAll` combines its arguments in order, so the generated field
      // order is only observable against an explicitly built combination — an
      // equality assertion moves both sides together and cannot see a swap. The
      // WAL record is the archetype whose last two hashed fields the
      // `function.arg4` mutator can transpose, so it carries the pin.
      final record = ZfaWalRecordMockData.single(seed: 1);
      expect(
        record.hashCode,
        Object.hashAll([
          record.sequence,
          record.intentName,
          record.intentDigest,
          ZorphyCollections.hash(record.wirePayload),
          record.replaySafe,
          record.status,
        ]),
      );
    });

    test('a replaySafe that is not a bool reports the field pointer', () {
      final probe = _probe(ZfaWalRecord.fromWire(wire({'replaySafe': 'yes'})));
      expect(probe.isOk, isFalse);
      expect(probe.violations.single.path, '/replaySafe');
      expect(probe.violations.single.expected, 'bool');
    });
  });
}
