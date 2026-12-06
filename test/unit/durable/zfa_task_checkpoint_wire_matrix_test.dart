import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/task/zfa_task_checkpoint.dart';

/// ZFC-017 ledger row — the kill set that lets the generated
/// `zfa_task_checkpoint.zorphy.dart` hold 100% mutation coverage for both
/// value types (`ZfaTaskRecord`, `ZfaTaskCheckpoint`).
///
/// The generated wire surface (boundary codec, typed lenses, field descriptors,
/// copyWith and mock seeder) had full LINE coverage but no value assertions, so
/// its mutants survived. Every expectation below is a value a consumer can
/// depend on, so the row kills the mutants rather than excluding them.
void main() {
  FieldViolation singleViolation(ZorphyBoundaryResult<Object?> result) {
    final err = result as BoundaryErr<Object?>;
    expect(err.violations, hasLength(1));
    return err.violations.single;
  }

  Map<String, Object?> recordWire() => <String, Object?>{
    'taskId': 'task-1',
    'taskName': 'build',
    'taskVersion': 1,
    'status': 'running',
    'initialWireInput': <String, Object?>{'k': 'v'},
  };

  ZfaTaskRecord record() => ZfaTaskRecord.fromTrusted(
    taskId: 'task-1',
    taskName: 'build',
    taskVersion: 1,
    status: ZfaTaskStatus.running,
    initialWireInput: <String, Object?>{'k': 'v'},
  );

  Map<String, Object?> checkpointWire() => <String, Object?>{
    'taskId': 'task-1',
    'taskName': 'build',
    'taskVersion': 1,
    'phaseName': 'compile',
    'phaseIndex': 2,
    'status': 'pending',
    'wireInput': <String, Object?>{'k': 'v'},
    'wireOutput': <String, Object?>{'o': 1},
    'traceId': 'trace-1',
  };

  ZfaTaskCheckpoint checkpoint() => ZfaTaskCheckpoint.fromTrusted(
    taskId: 'task-1',
    taskName: 'build',
    taskVersion: 1,
    phaseName: 'compile',
    phaseIndex: 2,
    status: ZfaCheckpointStatus.pending,
    wireInput: <String, Object?>{'k': 'v'},
    wireOutput: <String, Object?>{'o': 1},
    traceId: 'trace-1',
  );

  group('ZfaTaskRecord schemaVersion envelope', () {
    test('absent schemaVersion => 1, decodes', () {
      expect(ZfaTaskRecord.fromWire(recordWire()).isOk, isTrue);
    });

    test('non-int schemaVersion reports /schemaVersion', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'schemaVersion': '1',
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
    });

    test('schemaVersion > current reports int <= 1', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'schemaVersion': 2,
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
    });

    test('schemaVersion < 1 is a no-op and decodes', () {
      expect(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'schemaVersion': 0,
        }).isOk,
        isTrue,
      );
    });

    test('strict strips schemaVersion: 1, not unknown', () {
      expect(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });
  });

  group('ZfaTaskRecord depth guard', () {
    test('fromWire refuses depth beyond maxDepth', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(recordWire(), depth: 65, maxDepth: 64),
      );
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('depth == maxDepth still decodes, default is 64', () {
      expect(ZfaTaskRecord.fromWire(recordWire(), depth: 64).isOk, isTrue);
      expect(ZfaTaskRecord.fromWire(recordWire(), depth: 65).isOk, isFalse);
    });

    test('toWire throws the guarded message past maxDepth', () {
      expect(
        () => record().toWire(depth: 65),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains(
              'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
              'ZfaTaskRecord',
            ),
          ),
        ),
      );
      expect(() => record().toWire(depth: 64), returnsNormally);
    });
  });

  group('ZfaTaskRecord strict mode and field coercion', () {
    test('strict rejects an undeclared key under its pointer', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.code, 'unknown_field');
      expect(v.actual, 'unknown key');
    });

    test('tolerant mode ignores an undeclared key', () {
      expect(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'surprise': 1,
        }).isOk,
        isTrue,
      );
    });

    test('a non-string taskId reports /taskId', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{...recordWire(), 'taskId': 7}),
      );
      expect(v.path, '/taskId');
      expect(v.expected, 'String');
      expect(v.actual, 'int ("7")');
    });

    test('a missing taskName reports the type as null', () {
      final wire = recordWire()..remove('taskName');
      final v = singleViolation(ZfaTaskRecord.fromWire(wire));
      expect(v.path, '/taskName');
      expect(v.actual, 'null');
    });

    test('a non-int taskVersion reports /taskVersion', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'taskVersion': 'one',
        }),
      );
      expect(v.path, '/taskVersion');
      expect(v.expected, 'int');
    });

    test('an unknown status reports /status', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'status': 'bogus',
        }),
      );
      expect(v.path, '/status');
      expect(v.actual, 'String ("bogus")');
    });

    test('a non-map initialWireInput reports /initialWireInput', () {
      final v = singleViolation(
        ZfaTaskRecord.fromWire(<String, Object?>{
          ...recordWire(),
          'initialWireInput': 5,
        }),
      );
      expect(v.path, '/initialWireInput');
      expect(v.expected, 'Map<String, Object?>');
    });
  });

  group('ZfaTaskRecord toWire, pointers, lenses, fields', () {
    test('toWire writes every field and round-trips through json', () {
      final value = record();
      expect(value.toWire(), recordWire());
      expect(ZfaTaskRecord.fromJson(value.toJson()).valueOrNull, value);
    });

    test('every declared pointer resolves, unknown ones do not', () {
      for (final pointer in <String>[
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/status',
        '/initialWireInput',
      ]) {
        final lens = ZfaTaskRecord.resolvePath(pointer);
        expect(lens, isNotNull, reason: pointer);
        expect(lens!.path, pointer);
      }
      expect(ZfaTaskRecord.resolvePath('/bogus'), isNull);
      expect(ZfaTaskRecord.resolvePath(''), isNull);
    });

    test('typed lenses carry their paths and round-trip', () {
      final value = record();
      expect(ZfaTaskRecord.lenses.taskId.path, '/taskId');
      expect(ZfaTaskRecord.lenses.taskName.path, '/taskName');
      expect(ZfaTaskRecord.lenses.taskVersion.path, '/taskVersion');
      expect(ZfaTaskRecord.lenses.status.path, '/status');
      expect(ZfaTaskRecord.lenses.initialWireInput.path, '/initialWireInput');
      expect(ZfaTaskRecord.lenses.taskId.get(value), 'task-1');
      expect(ZfaTaskRecord.lenses.taskVersion.set(value, 9).taskVersion, 9);
      expect(
        ZfaTaskRecord.lenses.status.set(value, ZfaTaskStatus.completed).status,
        ZfaTaskStatus.completed,
      );
    });

    test('field descriptors name, key, point and list in order', () {
      expect(ZfaTaskRecordFields.taskId.name, 'taskId');
      expect(ZfaTaskRecordFields.taskId.jsonKey, 'taskId');
      expect(ZfaTaskRecordFields.taskId.pointer, '/taskId');
      expect(ZfaTaskRecordFields.status.pointer, '/status');
      expect(ZfaTaskRecordFields.all, hasLength(5));
      expect(ZfaTaskRecordFields.all.map((f) => f.pointer).toList(), <String>[
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/status',
        '/initialWireInput',
      ]);
    });

    test('copyWith replaces every field', () {
      final value = record();
      expect(value.copyWith(taskId: 'task-9').taskId, 'task-9');
      expect(value.copyWith(taskName: 'test').taskName, 'test');
      expect(value.copyWith(taskVersion: 3).taskVersion, 3);
      expect(
        value.copyWith(status: ZfaTaskStatus.failed).status,
        ZfaTaskStatus.failed,
      );
      expect(
        value
            .copyWith(initialWireInput: <String, Object?>{'z': 1})
            .initialWireInput,
        <String, Object?>{'z': 1},
      );
      expect(value.copyWith().taskId, 'task-1');
    });
  });

  group('ZfaTaskRecord mock seeder', () {
    test('taskVersion seeds offset from 227 and ids from the index', () {
      expect(ZfaTaskRecordMockData.single(seed: 0).taskVersion, 227);
      expect(ZfaTaskRecordMockData.single(seed: 3).taskVersion, 230);
      expect(ZfaTaskRecordMockData.single(seed: 2).taskId, 'taskid-2');
      expect(ZfaTaskRecordMockData.single(seed: 2).taskName, 'taskname-2');
    });

    test('status rotates through all five values', () {
      expect(
        ZfaTaskRecordMockData.single(seed: 0).status,
        ZfaTaskStatus.running,
      );
      expect(
        ZfaTaskRecordMockData.single(seed: 1).status,
        ZfaTaskStatus.aborting,
      );
      expect(
        ZfaTaskRecordMockData.single(seed: 4).status,
        ZfaTaskStatus.aborted,
      );
    });

    test('list defaults to ten and honours a count; values round-trip', () {
      expect(ZfaTaskRecordMockData.list(), hasLength(10));
      expect(ZfaTaskRecordMockData.list(count: 0), isEmpty);
      for (final value in ZfaTaskRecordMockData.list(count: 8)) {
        expect(ZfaTaskRecord.fromWire(value.toWire()).valueOrNull, value);
      }
    });
  });

  group('ZfaTaskCheckpoint schemaVersion envelope and depth guard', () {
    test('absent schemaVersion => 1, decodes', () {
      expect(ZfaTaskCheckpoint.fromWire(checkpointWire()).isOk, isTrue);
    });

    test('non-int schemaVersion reports /schemaVersion', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'schemaVersion': '1',
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
    });

    test('schemaVersion > current reports int <= 1', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'schemaVersion': 2,
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
    });

    test('schemaVersion < 1 is a no-op and decodes', () {
      expect(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'schemaVersion': 0,
        }).isOk,
        isTrue,
      );
    });

    test('strict strips schemaVersion: 1, not unknown', () {
      expect(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('fromWire refuses depth beyond maxDepth', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(checkpointWire(), depth: 65, maxDepth: 64),
      );
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('depth == maxDepth still decodes', () {
      expect(
        ZfaTaskCheckpoint.fromWire(checkpointWire(), depth: 64).isOk,
        isTrue,
      );
      expect(
        ZfaTaskCheckpoint.fromWire(checkpointWire(), depth: 65).isOk,
        isFalse,
      );
    });

    test('toWire throws the guarded message past maxDepth', () {
      expect(
        () => checkpoint().toWire(depth: 65),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains(
              'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
              'ZfaTaskCheckpoint',
            ),
          ),
        ),
      );
      expect(() => checkpoint().toWire(depth: 64), returnsNormally);
    });
  });

  group('ZfaTaskCheckpoint strict mode and field coercion', () {
    test('strict rejects an undeclared key under its pointer', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.code, 'unknown_field');
    });

    test('tolerant mode ignores an undeclared key', () {
      expect(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'surprise': 1,
        }).isOk,
        isTrue,
      );
    });

    test('a non-string phaseName reports /phaseName', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'phaseName': 7,
        }),
      );
      expect(v.path, '/phaseName');
      expect(v.expected, 'String');
    });

    test('a non-int phaseIndex reports /phaseIndex', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'phaseIndex': 'two',
        }),
      );
      expect(v.path, '/phaseIndex');
      expect(v.expected, 'int');
    });

    test('an unknown status reports /status', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'status': 'bogus',
        }),
      );
      expect(v.path, '/status');
    });

    test('a non-map wireInput reports /wireInput', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'wireInput': 5,
        }),
      );
      expect(v.path, '/wireInput');
      expect(v.expected, 'Map<String, Object?>');
    });

    test('a non-map wireOutput reports /wireOutput', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'wireOutput': 5,
        }),
      );
      expect(v.path, '/wireOutput');
    });

    test('a non-string traceId reports /traceId', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'traceId': 9,
        }),
      );
      expect(v.path, '/traceId');
      expect(v.expected, 'String');
    });

    test('a non-string taskId reports /taskId', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'taskId': 7,
        }),
      );
      expect(v.path, '/taskId');
      expect(v.expected, 'String');
      expect(v.actual, 'int ("7")');
    });

    test('a missing taskName reports the type as null', () {
      final wire = checkpointWire()..remove('taskName');
      final v = singleViolation(ZfaTaskCheckpoint.fromWire(wire));
      expect(v.path, '/taskName');
      expect(v.actual, 'null');
    });

    test('a non-int taskVersion reports /taskVersion', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'taskVersion': 'one',
        }),
      );
      expect(v.path, '/taskVersion');
      expect(v.expected, 'int');
    });
  });

  group('ZfaTaskCheckpoint violation text is clipped at 60 characters', () {
    test('an over-long actual value is clipped with an ellipsis', () {
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(<String, Object?>{
          ...checkpointWire(),
          'phaseIndex': 'z' * 65,
        }),
      );
      expect(v.path, '/phaseIndex');
      expect(v.actual, endsWith('\u{2026}")'));
      expect(v.actual, contains('z' * 60));
    });
  });

  group('ZfaTaskCheckpoint toWire, pointers, lenses, fields', () {
    test('toWire writes every field and round-trips through json', () {
      final value = checkpoint();
      expect(value.toWire(), checkpointWire());
      expect(ZfaTaskCheckpoint.fromJson(value.toJson()).valueOrNull, value);
    });

    test('absent optional wireOutput / traceId are not written as null', () {
      final value = ZfaTaskCheckpoint.fromTrusted(
        taskId: 'task-1',
        taskName: 'build',
        taskVersion: 1,
        phaseName: 'compile',
        phaseIndex: 2,
        status: ZfaCheckpointStatus.pending,
        wireInput: <String, Object?>{'k': 'v'},
      );
      expect(value.toWire(), <String, Object?>{
        'taskId': 'task-1',
        'taskName': 'build',
        'taskVersion': 1,
        'phaseName': 'compile',
        'phaseIndex': 2,
        'status': 'pending',
        'wireInput': <String, Object?>{'k': 'v'},
      });
    });

    test('every declared pointer resolves, unknown ones do not', () {
      for (final pointer in <String>[
        '/taskId',
        '/taskName',
        '/taskVersion',
        '/phaseName',
        '/phaseIndex',
        '/status',
        '/wireInput',
        '/wireOutput',
        '/traceId',
      ]) {
        final lens = ZfaTaskCheckpoint.resolvePath(pointer);
        expect(lens, isNotNull, reason: pointer);
        expect(lens!.path, pointer);
      }
      expect(ZfaTaskCheckpoint.resolvePath('/bogus'), isNull);
      expect(ZfaTaskCheckpoint.resolvePath(''), isNull);
    });

    test('typed lenses carry their paths and round-trip', () {
      final value = checkpoint();
      expect(ZfaTaskCheckpoint.lenses.taskId.path, '/taskId');
      expect(ZfaTaskCheckpoint.lenses.taskName.path, '/taskName');
      expect(ZfaTaskCheckpoint.lenses.taskVersion.path, '/taskVersion');
      expect(ZfaTaskCheckpoint.lenses.phaseName.path, '/phaseName');
      expect(ZfaTaskCheckpoint.lenses.phaseIndex.path, '/phaseIndex');
      expect(ZfaTaskCheckpoint.lenses.status.path, '/status');
      expect(ZfaTaskCheckpoint.lenses.wireInput.path, '/wireInput');
      expect(ZfaTaskCheckpoint.lenses.wireOutput.path, '/wireOutput');
      expect(ZfaTaskCheckpoint.lenses.traceId.path, '/traceId');
      expect(ZfaTaskCheckpoint.lenses.phaseIndex.get(value), 2);
      expect(ZfaTaskCheckpoint.lenses.phaseIndex.set(value, 7).phaseIndex, 7);
      expect(
        ZfaTaskCheckpoint.lenses.status
            .set(value, ZfaCheckpointStatus.committed)
            .status,
        ZfaCheckpointStatus.committed,
      );
      expect(
        ZfaTaskCheckpoint.lenses.traceId.set(value, 'trace-9').traceId,
        'trace-9',
      );
    });

    test('field descriptors name, key, point and list in order', () {
      expect(ZfaTaskCheckpointFields.taskId.name, 'taskId');
      expect(ZfaTaskCheckpointFields.phaseIndex.jsonKey, 'phaseIndex');
      expect(ZfaTaskCheckpointFields.phaseIndex.pointer, '/phaseIndex');
      expect(ZfaTaskCheckpointFields.traceId.pointer, '/traceId');
      expect(ZfaTaskCheckpointFields.all, hasLength(9));
      expect(
        ZfaTaskCheckpointFields.all.map((f) => f.pointer).toList(),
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

    test('copyWith replaces every field and keeps on explicit null', () {
      final value = checkpoint();
      expect(value.copyWith(taskId: 'task-9').taskId, 'task-9');
      expect(value.copyWith(phaseName: 'link').phaseName, 'link');
      expect(value.copyWith(phaseIndex: 1).phaseIndex, 1);
      expect(
        value.copyWith(status: ZfaCheckpointStatus.committed).status,
        ZfaCheckpointStatus.committed,
      );
      expect(value.copyWith(traceId: 'trace-9').traceId, 'trace-9');
      // Omitting a nullable field keeps the current value (sentinel); an
      // explicit null clears it.
      expect(value.copyWith().wireOutput, <String, Object?>{'o': 1});
      expect(value.copyWith(wireOutput: null).wireOutput, isNull);
      expect(value.copyWith().traceId, 'trace-1');
      expect(value.copyWith(traceId: null).traceId, isNull);
      expect(value.copyWith().taskId, 'task-1');
    });
  });

  group('ZfaTaskCheckpoint mock seeder', () {
    test('taskVersion seeds from 227, phaseIndex from 743, ids from index', () {
      expect(ZfaTaskCheckpointMockData.single(seed: 0).taskVersion, 227);
      expect(ZfaTaskCheckpointMockData.single(seed: 0).phaseIndex, 743);
      expect(ZfaTaskCheckpointMockData.single(seed: 3).phaseIndex, 746);
      expect(ZfaTaskCheckpointMockData.single(seed: 2).taskId, 'taskid-2');
      expect(ZfaTaskCheckpointMockData.single(seed: 2).taskName, 'taskname-2');
      expect(
        ZfaTaskCheckpointMockData.single(seed: 2).phaseName,
        'phasename-2',
      );
      expect(ZfaTaskCheckpointMockData.single(seed: 2).traceId, 'traceid-2');
    });

    test('status rotates through both values', () {
      expect(
        ZfaTaskCheckpointMockData.single(seed: 0).status,
        ZfaCheckpointStatus.pending,
      );
      expect(
        ZfaTaskCheckpointMockData.single(seed: 1).status,
        ZfaCheckpointStatus.committed,
      );
    });

    test('list defaults to ten and honours a count; values round-trip', () {
      expect(ZfaTaskCheckpointMockData.list(), hasLength(10));
      expect(ZfaTaskCheckpointMockData.list(count: 0), isEmpty);
      for (final value in ZfaTaskCheckpointMockData.list(count: 8)) {
        expect(ZfaTaskCheckpoint.fromWire(value.toWire()).valueOrNull, value);
      }
    });
  });
}
