import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../support/zorphy_wire_contract.dart';

/// The generated durable records' full wire contract: `BoundaryOk` round-trip,
/// per-field `BoundaryErr` paths, `==` / `hashCode` field sensitivity,
/// `copyWith`, `toString`, and every `resolvePath` pointer.
///
/// These four parts carry 122 of the kernel's mutation survivors. The mutants are
/// observable — a rewritten wire key, a dropped `==` conjunct, an omitted
/// `Object.hash` argument, or a `/` -> `\*` rewrite of a pointer key — so they
/// are killed here rather than excluded or hand-pinned per field.
///
/// `copyWith(field: null)` clearing is asserted for the nullable fields: these
/// `@ZorphyValue` parts route `copyWith` through `_zorphyCopyWithIdentical(...,
/// _sentinel)`, which keeps the old value only when the argument is the sentinel,
/// so an explicit `null` clears.
void main() {
  group('ZfaWalRecord', () {
    ZfaWalRecord build({
      int sequence = 7,
      String intentName = 'wal.append',
      String intentDigest = 'digest-1',
      Map<String, Object?>? wirePayload,
      bool replaySafe = true,
      ZfaWalStatus status = ZfaWalStatus.committed,
    }) => ZfaWalRecord.fromTrusted(
      sequence: sequence,
      intentName: intentName,
      intentDigest: intentDigest,
      wirePayload: wirePayload ?? <String, Object?>{'k': 'v'},
      replaySafe: replaySafe,
      status: status,
    );

    expectZorphyWireContract<ZfaWalRecord>(
      debugName: 'ZfaWalRecord',
      sample: build(),
      clone: build(),
      toWire: (v) => v.toWire(),
      fromWire: ZfaWalRecord.fromWire,
      resolvePath: ZfaWalRecord.resolvePath,
      pointerPaths: const <String>[
        '/sequence',
        '/intentName',
        '/intentDigest',
        '/wirePayload',
        '/replaySafe',
        '/status',
      ],
      fieldMutations: <String, ZfaWalRecord>{
        'sequence': build(sequence: 8),
        'intentName': build(intentName: 'wal.rollback'),
        'intentDigest': build(intentDigest: 'digest-2'),
        'wirePayload': build(wirePayload: <String, Object?>{'k': 'other'}),
        'replaySafe': build(replaySafe: false),
        'status': build(status: ZfaWalStatus.pending),
      },
    );
  });

  group('ZfaTaskRecord', () {
    ZfaTaskRecord build({
      String taskId = 'task-1',
      String taskName = 'sync-outbox',
      int taskVersion = 1,
      ZfaTaskStatus status = ZfaTaskStatus.running,
      Map<String, Object?>? initialWireInput,
    }) => ZfaTaskRecord.fromTrusted(
      taskId: taskId,
      taskName: taskName,
      taskVersion: taskVersion,
      status: status,
      initialWireInput: initialWireInput ?? <String, Object?>{'q': 1},
    );

    expectZorphyWireContract<ZfaTaskRecord>(
      debugName: 'ZfaTaskRecord',
      sample: build(),
      clone: build(),
      toWire: (v) => v.toWire(),
      fromWire: ZfaTaskRecord.fromWire,
      resolvePath: ZfaTaskRecord.resolvePath,
      pointerPaths: const <String>[
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/status',
        '/initialWireInput',
      ],
      fieldMutations: <String, ZfaTaskRecord>{
        'taskId': build(taskId: 'task-2'),
        'taskName': build(taskName: 'flush-cache'),
        'taskVersion': build(taskVersion: 2),
        'status': build(status: ZfaTaskStatus.completed),
        'initialWireInput': build(initialWireInput: <String, Object?>{'q': 2}),
      },
    );
  });

  group('ZfaTaskCheckpoint', () {
    ZfaTaskCheckpoint build({
      String taskId = 'task-1',
      String taskName = 'sync-outbox',
      int taskVersion = 1,
      String phaseName = 'phase-a',
      int phaseIndex = 2,
      ZfaCheckpointStatus status = ZfaCheckpointStatus.pending,
      Map<String, Object?>? wireInput,
      Map<String, Object?>? wireOutput = const <String, Object?>{'o': 2},
      String? traceId = 'trace-1',
    }) => ZfaTaskCheckpoint.fromTrusted(
      taskId: taskId,
      taskName: taskName,
      taskVersion: taskVersion,
      phaseName: phaseName,
      phaseIndex: phaseIndex,
      status: status,
      wireInput: wireInput ?? <String, Object?>{'i': 1},
      wireOutput: wireOutput,
      traceId: traceId,
    );

    expectZorphyWireContract<ZfaTaskCheckpoint>(
      debugName: 'ZfaTaskCheckpoint',
      sample: build(),
      clone: build(),
      toWire: (v) => v.toWire(),
      fromWire: ZfaTaskCheckpoint.fromWire,
      resolvePath: ZfaTaskCheckpoint.resolvePath,
      nullableWireKeys: const <String>{'wireOutput', 'traceId'},
      pointerPaths: const <String>[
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
      fieldMutations: <String, ZfaTaskCheckpoint>{
        'taskId': build(taskId: 'task-2'),
        'taskName': build(taskName: 'flush-cache'),
        'taskVersion': build(taskVersion: 2),
        'phaseName': build(phaseName: 'phase-b'),
        'phaseIndex': build(phaseIndex: 3),
        'status': build(status: ZfaCheckpointStatus.committed),
        'wireInput': build(wireInput: <String, Object?>{'i': 2}),
        'wireOutput': build(wireOutput: <String, Object?>{'o': 9}),
        'traceId': build(traceId: 'trace-2'),
      },
    );
  });

  group('ZfaIdempotencyRecord', () {
    ZfaIdempotencyRecord build({
      String requestId = 'req-1',
      String ownerId = 'owner-1',
      int leaseExpiresAtMillis = 1700000000000,
      ZfaIdempotencyStatus status = ZfaIdempotencyStatus.inFlight,
      ZfaReplayPolicy replayPolicy = ZfaReplayPolicy.safe,
      Map<String, Object?>? wireOutput = const <String, Object?>{'o': 1},
      Map<String, Object?>? partialOutput = const <String, Object?>{'p': 2},
      int? completedAtMillis,
    }) => ZfaIdempotencyRecord.fromTrusted(
      requestId: requestId,
      ownerId: ownerId,
      leaseExpiresAtMillis: leaseExpiresAtMillis,
      status: status,
      replayPolicy: replayPolicy,
      wireOutput: wireOutput,
      partialOutput: partialOutput,
      completedAtMillis: completedAtMillis,
    );

    expectZorphyWireContract<ZfaIdempotencyRecord>(
      debugName: 'ZfaIdempotencyRecord',
      sample: build(completedAtMillis: 1700000000001),
      clone: build(completedAtMillis: 1700000000001),
      toWire: (v) => v.toWire(),
      fromWire: ZfaIdempotencyRecord.fromWire,
      resolvePath: ZfaIdempotencyRecord.resolvePath,
      nullableWireKeys: const <String>{
        'wireOutput',
        'partialOutput',
        'completedAtMillis',
      },
      pointerPaths: const <String>[
        '/requestId',
        '/ownerId',
        '/leaseExpiresAtMillis',
        '/status',
        '/replayPolicy',
        '/wireOutput',
        '/partialOutput',
        '/completedAtMillis',
      ],
      fieldMutations: <String, ZfaIdempotencyRecord>{
        'requestId': build(
          requestId: 'req-2',
          completedAtMillis: 1700000000001,
        ),
        'ownerId': build(ownerId: 'owner-2', completedAtMillis: 1700000000001),
        'leaseExpiresAtMillis': build(
          leaseExpiresAtMillis: 1700000000002,
          completedAtMillis: 1700000000001,
        ),
        'status': build(
          status: ZfaIdempotencyStatus.committed,
          completedAtMillis: 1700000000001,
        ),
        'replayPolicy': build(
          replayPolicy: ZfaReplayPolicy.unsafe,
          completedAtMillis: 1700000000001,
        ),
        'wireOutput': build(
          wireOutput: <String, Object?>{'o': 9},
          completedAtMillis: 1700000000001,
        ),
        'partialOutput': build(
          partialOutput: <String, Object?>{'p': 9},
          completedAtMillis: 1700000000001,
        ),
        'completedAtMillis': build(completedAtMillis: 1700000000002),
      },
    );
  });
}
