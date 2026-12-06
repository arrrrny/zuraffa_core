import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
// The generated field/seed companions are deliberately outside `durable.dart`'s
// `show` allowlist (AGENTS.md rule 2 — the public surface is pinned), so the
// kill set reaches them through the library they are generated into, exactly as
// the release gates reach their subjects.
import 'package:zuraffa_core/src/durable/task/zfa_task_checkpoint.dart'
    show
        ZfaTaskCheckpointFields,
        ZfaTaskCheckpointMockData,
        ZfaTaskRecordFields,
        ZfaTaskRecordMockData;

// ZFC-017 ledger row — the kill set that lets
// `zfa_task_checkpoint.zorphy.dart` (both of its descriptors) enter
// `mutation-scope.xml` (zuraffa_core#114).
//
// The generated wire surface of `ZfaTaskRecord` and `ZfaTaskCheckpoint` had
// 100% LINE coverage and 164 surviving mutants: the JSON-Pointer literals
// (`'/taskId'` -> `'*taskId'`, `builtin.arith.div`) on the decode paths, lens
// paths, field pointers and `resolvePath` switch keys; the `maxDepth = 64`
// defaults and the `max_depth_exceeded` messages; the schemaVersion ladders; the
// strict-mode `unknown_field` rejections; the nullable-optional branches on both
// the decode and the encode side; the map-element null branches; the
// `_boundaryDescribe` clipping; the mock-seeder constants; and the
// `violations.add(...)` deletions (`builtin.function.removeVoidCall*`).
//
// Every expectation below is a value a resumed task depends on, so the row kills
// the mutants rather than excluding them.
void main() {
  group('ZfaTaskRecord', () {
    ZfaTaskRecord record({
      String taskId = 'task',
      String taskName = 'Order',
      int taskVersion = 1,
      ZfaTaskStatus status = ZfaTaskStatus.running,
      Map<String, Object?> initialWireInput = const <String, Object?>{
        'id': 'o1',
      },
    }) => ZfaTaskRecord.fromTrusted(
      taskId: taskId,
      taskName: taskName,
      taskVersion: taskVersion,
      status: status,
      initialWireInput: initialWireInput,
    );

    Map<String, Object?> wire() => record().toWire();

    FieldViolation singleViolation(ZorphyBoundaryResult<ZfaTaskRecord> result) {
      final err = result as BoundaryErr<ZfaTaskRecord>;
      expect(err.violations, hasLength(1));
      return err.violations.single;
    }

    const wrongKinds = <String, Object?>{
      'taskId': 7,
      'taskName': 7,
      'taskVersion': 'one',
      'status': 7,
      'initialWireInput': 'nope',
    };

    test('a non-int schemaVersion is a violation at the version pointer', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': '1',
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
      expect(v.actual, 'String ("1")');
    });

    test('a schemaVersion above the ceiling names the accepted range', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': 2,
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
      expect(v.actual, 'int ("2")');
    });

    test('a schemaVersion at the ceiling decodes and is stripped', () {
      final result = ZfaTaskRecord.fromWire(<String, Object?>{
        ...wire(),
        'schemaVersion': 1,
      }, mode: ZorphyWireMode.strict);
      expect(
        result.fold<Object?>((value) => value, (failure) => failure),
        record(),
      );
    });

    test('a schemaVersion below 1 is tolerated as a legacy record', () {
      expect(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': 0,
        }).isOk,
        isTrue,
      );
    });

    test('a depth past the ceiling fails closed at the root pointer', () {
      final v = singleViolation(ZfaTaskRecord.fromWire(wire(), depth: 65));
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('a depth exactly at the ceiling still decodes', () {
      expect(ZfaTaskRecord.fromWire(wire(), depth: 64).isOk, isTrue);
    });

    test('a caller-supplied maxDepth is the ceiling that is reported', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(wire(), depth: 3, maxDepth: 2),
      );
      expect(v.expected, 'depth <= 2');
      expect(v.actual, 'depth 3');
    });

    test('an undeclared key is reported at its own pointer in strict mode', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...wire(),
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.expected, 'a declared field');
      expect(v.actual, 'unknown key');
      expect(v.code, 'unknown_field');
    });

    test('a declared key never trips the strict pass', () {
      expect(
        ZfaTaskRecord.fromWire(wire(), mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('tolerant mode drops an undeclared key without complaining', () {
      final result = ZfaTaskRecord.fromWire(<String, Object?>{
        ...wire(),
        'surprise': 1,
      });
      expect(
        result.fold<Object?>((value) => value, (failure) => failure),
        record(),
      );
    });

    for (final entry in wrongKinds.entries) {
      test('a mistyped ${entry.key} is a violation at its pointer', () {
        final v = singleViolation(
          ZfaTaskRecord.fromWire(<String, Object?>{
            ...wire(),
            entry.key: entry.value,
          }),
        );
        expect(v.path, '/${entry.key}');
      });
    }

    test('a mistyped field reports its runtime type and value text', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...wire(),
          'taskVersion': 'one',
        }),
      );
      expect(v.expected, 'int');
      expect(v.actual, 'String ("one")');
    });

    test('a long value is clipped to sixty characters plus an ellipsis', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...wire(),
          'taskVersion': 'x' * 65,
        }),
      );
      expect(v.actual, 'String ("${'x' * 60}\u{2026}")');
    });

    test('a mistyped status names the accepted enum values', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{...wire(), 'status': 'nope'}),
      );
      expect(v.path, '/status');
      expect(
        v.expected,
        'one of: running, aborting, completed, failed, aborted',
      );
      expect(v.actual, 'String ("nope")');
    });

    test('a null element inside initialWireInput survives the decode', () {
      final result = ZfaTaskRecord.fromWire(<String, Object?>{
        ...wire(),
        'initialWireInput': <String, Object?>{'n': null, 'id': 'o1'},
      });
      final decoded = result.fold<ZfaTaskRecord?>((v) => v, (_) => null);
      expect(decoded!.initialWireInput, <String, Object?>{
        'n': null,
        'id': 'o1',
      });
    });

    test('every field is encoded and the enum goes out by name', () {
      expect(wire(), <String, Object?>{
        'taskId': 'task',
        'taskName': 'Order',
        'taskVersion': 1,
        'status': 'running',
        'initialWireInput': <String, Object?>{'id': 'o1'},
      });
    });

    test('toWire fails closed past the ceiling with the guarded message', () {
      expect(
        () => record().toWire(depth: 65),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
                'ZfaTaskRecord',
          ),
        ),
      );
      expect(() => record().toWire(depth: 64), returnsNormally);
    });

    test('an empty copyWith keeps every field', () {
      expect(record().copyWith(), record());
      expect(record().copyWith(taskVersion: 2), record(taskVersion: 2));
      expect(
        record().copyWith(
          initialWireInput: const <String, Object?>{'id': 'o2'},
        ),
        record(initialWireInput: const <String, Object?>{'id': 'o2'}),
      );
    });

    for (final field in wrongKinds.keys) {
      test('a /\$field pointer resolves to a lens that names it', () {
        final lens = ZfaTaskRecord.resolvePath('/$field');
        expect(lens, isNotNull);
        expect(lens!.path, '/$field');
      });
    }

    test('an undeclared pointer resolves to null', () {
      expect(ZfaTaskRecord.resolvePath('/nope'), isNull);
    });

    test('one lens per writable field, each naming its pointer', () {
      expect(
        <String>[
          ZfaTaskRecord.lenses.taskId.path,
          ZfaTaskRecord.lenses.taskName.path,
          ZfaTaskRecord.lenses.taskVersion.path,
          ZfaTaskRecord.lenses.status.path,
          ZfaTaskRecord.lenses.initialWireInput.path,
        ],
        <String>[
          '/taskId',
          '/taskName',
          '/taskVersion',
          '/status',
          '/initialWireInput',
        ],
      );
    });

    test('one descriptor per field, each naming its pointer and wire key', () {
      const pointers = <String>[
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/status',
        '/initialWireInput',
      ];
      const names = <String>[
        'taskId',
        'taskName',
        'taskVersion',
        'status',
        'initialWireInput',
      ];
      expect(<String>[
        ZfaTaskRecordFields.taskId.pointer,
        ZfaTaskRecordFields.taskName.pointer,
        ZfaTaskRecordFields.taskVersion.pointer,
        ZfaTaskRecordFields.status.pointer,
        ZfaTaskRecordFields.initialWireInput.pointer,
      ], pointers);
      expect(ZfaTaskRecordFields.all.map((field) => field.pointer), pointers);
      expect(ZfaTaskRecordFields.all.map((field) => field.name), names);
      expect(ZfaTaskRecordFields.all.map((field) => field.jsonKey), names);
    });

    test('a descriptor and a lens read and write their own field', () {
      expect(ZfaTaskRecordFields.taskVersion.get(record()), 1);
      expect(
        ZfaTaskRecordFields.taskVersion.set(record(), 4),
        record(taskVersion: 4),
      );
      expect(
        ZfaTaskRecord.lenses.status.set(record(), ZfaTaskStatus.completed),
        record(status: ZfaTaskStatus.completed),
      );
    });

    test('the seed rotates the version past its 227 offset', () {
      expect(ZfaTaskRecordMockData.single(seed: 0).taskVersion, 227);
      expect(ZfaTaskRecordMockData.single(seed: 5).taskVersion, 232);
    });

    test('the seed labels every dashed string field', () {
      final seeded = ZfaTaskRecordMockData.single(seed: 5);
      expect(seeded.taskId, 'taskid-5');
      expect(seeded.taskName, 'taskname-5');
    });

    test('the list defaults to ten distinct seeds', () {
      expect(ZfaTaskRecordMockData.list(), hasLength(10));
      expect(
        ZfaTaskRecordMockData.list(count: 3).map((row) => row.taskVersion),
        <int>[227, 228, 229],
      );
    });

    test('the hash combines the fields in declaration order', () {
      final value = record();
      expect(
        value.hashCode,
        Object.hashAll(<Object?>[
          value.taskId,
          value.taskName,
          value.taskVersion,
          value.status,
          ZorphyCollections.hash(value.initialWireInput),
        ]),
      );
    });
  });

  group('ZfaTaskCheckpoint', () {
    ZfaTaskCheckpoint checkpoint({
      String taskId = 'task',
      String taskName = 'Order',
      int taskVersion = 1,
      String phaseName = 'charge',
      int phaseIndex = 0,
      ZfaCheckpointStatus status = ZfaCheckpointStatus.committed,
      Map<String, Object?> wireInput = const <String, Object?>{'in': 1},
      Map<String, Object?>? wireOutput = const <String, Object?>{'out': 2},
      String? traceId,
    }) => ZfaTaskCheckpoint.fromTrusted(
      taskId: taskId,
      taskName: taskName,
      taskVersion: taskVersion,
      phaseName: phaseName,
      phaseIndex: phaseIndex,
      status: status,
      wireInput: wireInput,
      wireOutput: wireOutput,
      traceId: traceId,
    );

    Map<String, Object?> wire() => checkpoint().toWire();

    FieldViolation singleViolation(
      ZorphyBoundaryResult<ZfaTaskCheckpoint> result,
    ) {
      final err = result as BoundaryErr<ZfaTaskCheckpoint>;
      expect(err.violations, hasLength(1));
      return err.violations.single;
    }

    const wrongKinds = <String, Object?>{
      'taskId': 7,
      'taskName': 7,
      'taskVersion': 'one',
      'phaseName': 7,
      'phaseIndex': 'zero',
      'status': 7,
      'wireInput': 'nope',
      'wireOutput': 'nope',
      'traceId': 7,
    };

    test('a non-int schemaVersion is a violation at the version pointer', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': '1',
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
      expect(v.actual, 'String ("1")');
    });

    test('a schemaVersion above the ceiling names the accepted range', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': 2,
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
      expect(v.actual, 'int ("2")');
    });

    test('a schemaVersion at the ceiling decodes and is stripped', () {
      final result = ZfaTaskCheckpoint.fromWire(<String, Object?>{
        ...wire(),
        'schemaVersion': 1,
      }, mode: ZorphyWireMode.strict);
      expect(
        result.fold<Object?>((value) => value, (failure) => failure),
        checkpoint(),
      );
    });

    test('a schemaVersion below 1 is tolerated as a legacy record', () {
      expect(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': 0,
        }).isOk,
        isTrue,
      );
    });

    test('a depth past the ceiling fails closed at the root pointer', () {
      final v = singleViolation(ZfaTaskCheckpoint.fromWire(wire(), depth: 65));
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('a depth exactly at the ceiling still decodes', () {
      expect(ZfaTaskCheckpoint.fromWire(wire(), depth: 64).isOk, isTrue);
    });

    test('a caller-supplied maxDepth is the ceiling that is reported', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(wire(), depth: 3, maxDepth: 2),
      );
      expect(v.expected, 'depth <= 2');
      expect(v.actual, 'depth 3');
    });

    test('an undeclared key is reported at its own pointer in strict mode', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...wire(),
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.expected, 'a declared field');
      expect(v.actual, 'unknown key');
      expect(v.code, 'unknown_field');
    });

    test('a declared key never trips the strict pass', () {
      expect(
        ZfaTaskCheckpoint.fromWire(wire(), mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('tolerant mode drops an undeclared key without complaining', () {
      final result = ZfaTaskCheckpoint.fromWire(<String, Object?>{
        ...wire(),
        'surprise': 1,
      });
      expect(
        result.fold<Object?>((value) => value, (failure) => failure),
        checkpoint(),
      );
    });

    for (final entry in wrongKinds.entries) {
      test('a mistyped ${entry.key} is a violation at its pointer', () {
        final v = singleViolation(
          ZfaTaskCheckpoint.fromWire(<String, Object?>{
            ...wire(),
            entry.key: entry.value,
          }),
        );
        expect(v.path, '/${entry.key}');
      });
    }

    test('a mistyped field reports its runtime type and value text', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...wire(),
          'phaseIndex': 'zero',
        }),
      );
      expect(v.expected, 'int');
      expect(v.actual, 'String ("zero")');
    });

    test('a long value is clipped to sixty characters plus an ellipsis', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...wire(),
          'phaseIndex': 'x' * 65,
        }),
      );
      expect(v.actual, 'String ("${'x' * 60}\u{2026}")');
    });

    test('a mistyped status names the accepted enum values', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...wire(),
          'status': 'nope',
        }),
      );
      expect(v.path, '/status');
      expect(v.expected, 'one of: pending, committed');
    });

    test('a null element inside a map field survives the decode', () {
      final result = ZfaTaskCheckpoint.fromWire(<String, Object?>{
        ...wire(),
        'wireInput': <String, Object?>{'n': null, 'in': 1},
        'wireOutput': <String, Object?>{'n': null, 'out': 2},
      });
      final decoded = result.fold<ZfaTaskCheckpoint?>((v) => v, (_) => null);
      expect(decoded!.wireInput, <String, Object?>{'n': null, 'in': 1});
      expect(decoded.wireOutput, <String, Object?>{'n': null, 'out': 2});
    });

    test('an absent optional decodes to null rather than a violation', () {
      final result = ZfaTaskCheckpoint.fromWire(<String, Object?>{
        ...wire(),
        'wireOutput': null,
        'traceId': null,
      });
      final decoded = result.fold<ZfaTaskCheckpoint?>((v) => v, (_) => null);
      expect(decoded!.wireOutput, isNull);
      expect(decoded.traceId, isNull);
    });

    test('a pending checkpoint needs no wireOutput nor traceId', () {
      final decoded = ZfaTaskCheckpoint.fromWire(<String, Object?>{
        'taskId': 'task',
        'taskName': 'Order',
        'taskVersion': 1,
        'phaseName': 'charge',
        'phaseIndex': 0,
        'status': 'pending',
        'wireInput': <String, Object?>{'in': 1},
      }).fold<ZfaTaskCheckpoint?>((v) => v, (_) => null);
      expect(
        decoded,
        checkpoint(status: ZfaCheckpointStatus.pending, wireOutput: null),
      );
    });

    test('every populated field is encoded, the enum by name', () {
      expect(checkpoint(traceId: 'trace').toWire(), <String, Object?>{
        'taskId': 'task',
        'taskName': 'Order',
        'taskVersion': 1,
        'phaseName': 'charge',
        'phaseIndex': 0,
        'status': 'committed',
        'wireInput': <String, Object?>{'in': 1},
        'wireOutput': <String, Object?>{'out': 2},
        'traceId': 'trace',
      });
    });

    test('a null optional is omitted from the wire form', () {
      final encoded = checkpoint(wireOutput: null, traceId: null).toWire();
      expect(encoded.containsKey('wireOutput'), isFalse);
      expect(encoded.containsKey('traceId'), isFalse);
    });

    test('toWire fails closed past the ceiling with the guarded message', () {
      expect(
        () => checkpoint().toWire(depth: 65),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
                'ZfaTaskCheckpoint',
          ),
        ),
      );
      expect(() => checkpoint().toWire(depth: 64), returnsNormally);
    });

    test(
      'an explicit null clears a nullable field; empty copyWith keeps it',
      () {
        final bare = checkpoint(wireOutput: null, traceId: null);
        expect(bare.copyWith(), bare);
        expect(checkpoint().copyWith(), checkpoint());
        expect(checkpoint().copyWith(wireOutput: null).wireOutput, isNull);
        expect(checkpoint().copyWith(traceId: null).traceId, isNull);
        expect(
          checkpoint(traceId: 'trace').copyWith(traceId: null),
          isNot(checkpoint(traceId: 'trace')),
        );
      },
    );

    test('each field is replaceable on its own', () {
      expect(checkpoint().copyWith(phaseIndex: 2), checkpoint(phaseIndex: 2));
      expect(checkpoint().copyWith(phaseName: 'p'), checkpoint(phaseName: 'p'));
      expect(
        checkpoint().copyWith(status: ZfaCheckpointStatus.pending),
        checkpoint(status: ZfaCheckpointStatus.pending),
      );
      expect(
        checkpoint().copyWith(wireInput: const <String, Object?>{'in': 9}),
        checkpoint(wireInput: const <String, Object?>{'in': 9}),
      );
      expect(checkpoint().copyWith(traceId: 't'), checkpoint(traceId: 't'));
    });

    for (final field in wrongKinds.keys) {
      test('a /\$field pointer resolves to a lens that names it', () {
        final lens = ZfaTaskCheckpoint.resolvePath('/$field');
        expect(lens, isNotNull);
        expect(lens!.path, '/$field');
      });
    }

    test('an undeclared pointer resolves to null', () {
      expect(ZfaTaskCheckpoint.resolvePath('/nope'), isNull);
    });

    test('one lens per writable field, each naming its pointer', () {
      expect(
        <String>[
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
        <String>[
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
      );
    });

    test('one descriptor per field, each naming its pointer and wire key', () {
      const pointers = <String>[
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/phaseName',
        '/phaseIndex',
        '/status',
        '/wireInput',
        '/wireOutput',
        '/traceId',
      ];
      const names = <String>[
        'taskId',
        'taskName',
        'taskVersion',
        'phaseName',
        'phaseIndex',
        'status',
        'wireInput',
        'wireOutput',
        'traceId',
      ];
      expect(<String>[
        ZfaTaskCheckpointFields.taskId.pointer,
        ZfaTaskCheckpointFields.taskName.pointer,
        ZfaTaskCheckpointFields.taskVersion.pointer,
        ZfaTaskCheckpointFields.phaseName.pointer,
        ZfaTaskCheckpointFields.phaseIndex.pointer,
        ZfaTaskCheckpointFields.status.pointer,
        ZfaTaskCheckpointFields.wireInput.pointer,
        ZfaTaskCheckpointFields.wireOutput.pointer,
        ZfaTaskCheckpointFields.traceId.pointer,
      ], pointers);
      expect(
        ZfaTaskCheckpointFields.all.map((field) => field.pointer),
        pointers,
      );
      expect(ZfaTaskCheckpointFields.all.map((field) => field.name), names);
      expect(ZfaTaskCheckpointFields.all.map((field) => field.jsonKey), names);
    });

    test('a descriptor and a lens read and write their own field', () {
      expect(ZfaTaskCheckpointFields.phaseIndex.get(checkpoint()), 0);
      expect(
        ZfaTaskCheckpointFields.phaseIndex.set(checkpoint(), 3),
        checkpoint(phaseIndex: 3),
      );
      expect(
        ZfaTaskCheckpoint.lenses.traceId.set(checkpoint(), 't'),
        checkpoint(traceId: 't'),
      );
    });

    test('the seed rotates both integer fields past their offsets', () {
      expect(ZfaTaskCheckpointMockData.single(seed: 0).taskVersion, 227);
      expect(ZfaTaskCheckpointMockData.single(seed: 5).taskVersion, 232);
      expect(ZfaTaskCheckpointMockData.single(seed: 0).phaseIndex, 743);
      expect(ZfaTaskCheckpointMockData.single(seed: 5).phaseIndex, 748);
    });

    test('the seed labels every dashed string field', () {
      final seeded = ZfaTaskCheckpointMockData.single(seed: 5);
      expect(seeded.taskId, 'taskid-5');
      expect(seeded.taskName, 'taskname-5');
      expect(seeded.phaseName, 'phasename-5');
      expect(seeded.traceId, 'traceid-5');
    });

    test('the seed rotates the checkpoint status enum', () {
      expect(
        ZfaTaskCheckpointMockData.single(seed: 0).status,
        ZfaCheckpointStatus.values[0],
      );
      expect(
        ZfaTaskCheckpointMockData.single(seed: 1).status,
        ZfaCheckpointStatus.values[1],
      );
    });

    test('the list defaults to ten distinct seeds', () {
      expect(ZfaTaskCheckpointMockData.list(), hasLength(10));
      expect(
        ZfaTaskCheckpointMockData.list(count: 3).map((row) => row.phaseIndex),
        <int>[743, 744, 745],
      );
    });

    test('the hash combines the fields in declaration order', () {
      final value = checkpoint(traceId: 'trace');
      expect(
        value.hashCode,
        Object.hashAll(<Object?>[
          value.taskId,
          value.taskName,
          value.taskVersion,
          value.phaseName,
          value.phaseIndex,
          value.status,
          ZorphyCollections.hash(value.wireInput),
          ZorphyCollections.hash(value.wireOutput),
          value.traceId,
        ]),
      );
    });
  });
}
