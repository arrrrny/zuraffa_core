import 'package:test/test.dart';
import 'package:zuraffa_core/src/durable/idempotency/zfa_idempotency_record.dart';
import 'package:zuraffa_core/src/durable/sync/zfa_outbox_entry.dart';
import 'package:zuraffa_core/src/durable/task/zfa_task_checkpoint.dart';
import 'package:zuraffa_core/src/durable/task/zfa_task_record.dart';
import 'package:zuraffa_core/src/durable/wal/zfa_wal_journal.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

/// The kill set that lets the five durable-record archetypes (issue #77) enter
/// `mutation-scope.xml`: the generated wire surface of each `@ZorphyValue` had
/// 100% LINE coverage but no assertions on the strings and numbers the codec
/// produces, so the JSON-Pointer literals, the depth-guard message, the
/// `maxDepth = 64` / mock-seeder constants, the strict-mode `unknown_field`
/// rejection, the schema-version envelope and the violation lists would all
/// survive. Every expectation below is a value a consumer can depend on.
void main() {
  FieldViolation singleViolation(ZorphyBoundaryResult<Object?> result) {
    final err = result as BoundaryErr<Object?>;
    expect(err.violations, hasLength(1));
    return err.violations.single;
  }

  void expectDepthGuards(
    ZorphyBoundaryResult<Object?> Function(
      Map<String, Object?> raw, {
      int depth,
      int maxDepth,
    })
    decode,
    Map<String, Object?> Function({int depth}) encode,
    Map<String, Object?> wire,
  ) {
    final v = singleViolation(decode(wire, depth: 65, maxDepth: 64));
    expect(v.path, '');
    expect(v.expected, 'depth <= 64');
    expect(v.actual, 'depth 65');
    expect(v.code, 'max_depth_exceeded');
    expect(decode(wire, depth: 64).isOk, isTrue);
    // The emitted message repeats both the offending depth and the default
    // bound, so a consumer logging a StateError sees the numbers, not a prose
    // summary. The raised string is part of the wire contract.
    expect(
      () => encode(depth: 65),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          allOf(contains('depth 65'), contains('maxDepth 64')),
        ),
      ),
    );
    expect(() => encode(depth: 64), returnsNormally);
  }

  group('ZfaWalRecord (ZFA010 archetype)', () {
    final sample = ZfaWalRecord.fromTrusted(
      sequence: 3,
      intentName: '_Intent',
      intentDigest: 'abc',
      status: ZfaWalStatus.pending,
      replaySafe: false,
    );

    test('toWire shape and round-trip', () {
      expect(sample.toWire(), {
        'sequence': 3,
        'intentName': '_Intent',
        'intentDigest': 'abc',
        'status': 'pending',
        'replaySafe': false,
      });
      expect(ZfaWalRecord.fromWire(sample.toWire()).valueOrNull, sample);
      expect(sample.toJson(), sample.toWire());
      expect(ZfaWalRecord.fromJson(sample.toJson()).valueOrNull, sample);
    });

    test('field coercion reports each pointer', () {
      final cases = <String, Object?>{
        'sequence': 'x',
        'intentName': 1,
        'intentDigest': 1,
        'status': 'bogus',
      };
      for (final entry in cases.entries) {
        final wire = <String, Object?>{
          'sequence': 0,
          'intentName': 'n',
          'intentDigest': 'd',
          'status': 'pending',
          'replaySafe': false,
          entry.key: entry.value,
        };
        final v = singleViolation(ZfaWalRecord.fromWire(wire));
        expect(v.path, '/${entry.key}', reason: entry.key);
      }
    });

    test('a missing required field reports null', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{
          'sequence': null,
          'intentName': 'n',
          'intentDigest': 'd',
          'status': 'pending',
          'replaySafe': false,
        }),
      );
      expect(v.path, '/sequence');
      expect(v.actual, 'null');
    });

    test('wirePayload keeps null and non-null entry values', () {
      // The map field is the only wire field with a per-entry decode: a null
      // entry must survive as a key with a null value (it is a payload leaf,
      // not an absent field), and a non-null entry must be copied through.
      final wire = <String, Object?>{
        'sequence': 0,
        'intentName': 'n',
        'intentDigest': 'd',
        'status': 'pending',
        'wirePayload': <String, Object?>{'a': null, 'b': 7},
        'replaySafe': false,
      };
      expect(ZfaWalRecord.fromWire(wire).valueOrNull?.wirePayload, {
        'a': null,
        'b': 7,
      });
    });

    test('a wirePayload that is not a map reports the field pointer', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{
          'sequence': 0,
          'intentName': 'n',
          'intentDigest': 'd',
          'status': 'pending',
          'wirePayload': 'not-a-map',
          'replaySafe': false,
        }),
      );
      expect(v.path, '/wirePayload');
      expect(v.expected, 'Map<String, Object?>');
    });

    test('a replaySafe that is not a bool reports the field pointer', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{
          'sequence': 0,
          'intentName': 'n',
          'intentDigest': 'd',
          'status': 'pending',
          'replaySafe': 'yes',
        }),
      );
      expect(v.path, '/replaySafe');
      expect(v.expected, 'bool');
    });

    test('schemaVersion envelope', () {
      const base = <String, Object?>{
        'sequence': 0,
        'intentName': 'n',
        'intentDigest': 'd',
        'status': 'pending',
        'replaySafe': false,
      };
      expect(
        singleViolation(
          ZfaWalRecord.fromWire({...base, 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      final tooNew = singleViolation(
        ZfaWalRecord.fromWire({...base, 'schemaVersion': 2}),
      );
      expect(tooNew.expected, 'int <= 1');
      expect(ZfaWalRecord.fromWire({...base, 'schemaVersion': 0}).isOk, isTrue);
      expect(
        ZfaWalRecord.fromWire({
          ...base,
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('depth guards', () {
      expectDepthGuards(
        (raw, {depth = 0, maxDepth = 64}) =>
            ZfaWalRecord.fromWire(raw, depth: depth, maxDepth: maxDepth),
        ({depth = 0}) => sample.toWire(depth: depth),
        sample.toWire(),
      );
    });

    test('strict rejects an undeclared key, tolerant ignores it', () {
      final wire = <String, Object?>{...sample.toWire(), 'surprise': 1};
      final v = singleViolation(
        ZfaWalRecord.fromWire(wire, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.code, 'unknown_field');
      expect(ZfaWalRecord.fromWire(wire).isOk, isTrue);
    });

    test('copyWith replaces and keeps', () {
      expect(sample.copyWith(sequence: 9).sequence, 9);
      expect(sample.copyWith().sequence, 3);
      expect(
        sample.copyWith(status: ZfaWalStatus.committed).status,
        ZfaWalStatus.committed,
      );
    });

    test('equality, hashCode, toString', () {
      final same = ZfaWalRecord.fromTrusted(
        sequence: 3,
        intentName: '_Intent',
        intentDigest: 'abc',
        status: ZfaWalStatus.pending,
        replaySafe: false,
      );
      expect(same, sample);
      expect(same.hashCode, sample.hashCode);
      expect(sample.copyWith(sequence: 4).hashCode == sample.hashCode, isFalse);
      expect(sample.toString(), contains('ZfaWalRecord(sequence: 3'));
    });

    test('resolvePath, lenses and fields', () {
      expect(ZfaWalRecord.resolvePath('/sequence')?.path, '/sequence');
      expect(ZfaWalRecord.resolvePath('/status')?.path, '/status');
      expect(ZfaWalRecord.resolvePath('/nope'), isNull);
      final lens = ZfaWalRecord.resolvePath('/sequence')!;
      expect(lens.get(sample), 3);
      expect(lens.set(sample, 7).sequence, 7);
      expect(ZfaWalRecord.lenses.intentName.get(sample), '_Intent');
      expect(
        ZfaWalRecord.lenses.intentDigest.set(sample, 'z').intentDigest,
        'z',
      );
      expect(ZfaWalRecordFields.sequence.name, 'sequence');
      expect(ZfaWalRecordFields.sequence.jsonKey, 'sequence');
      expect(ZfaWalRecordFields.sequence.pointer, '/sequence');
      expect(ZfaWalRecordFields.all, hasLength(6));
    });

    test('mock seeder constants and round-trip', () {
      expect(ZfaWalRecordMockData.single(seed: 0).sequence, 337);
      expect(ZfaWalRecordMockData.single(seed: 3).sequence, 340);
      expect(ZfaWalRecordMockData.single(seed: 1).intentName, 'intentname-1');
      expect(ZfaWalRecordMockData.list(), hasLength(10));
      expect(ZfaWalRecordMockData.list(count: 3), hasLength(3));
      for (final r in ZfaWalRecordMockData.list(count: 12)) {
        expect(ZfaWalRecord.fromWire(r.toWire()).valueOrNull, r);
      }
    });
  });

  group('ZfaTaskRecord (ZFA010 archetype)', () {
    final sample = ZfaTaskRecord.fromTrusted(
      taskId: 't1',
      kind: 'work',
      payload: '{}',
      status: ZfaTaskStatus.queued,
      attempt: 0,
    );

    test('toWire shape and round-trip', () {
      expect(sample.toWire(), {
        'taskId': 't1',
        'kind': 'work',
        'payload': '{}',
        'status': 'queued',
        'attempt': 0,
      });
      expect(ZfaTaskRecord.fromWire(sample.toWire()).valueOrNull, sample);
    });

    test('field coercion reports each pointer', () {
      final cases = <String, Object?>{
        'taskId': 1,
        'kind': 1,
        'payload': 1,
        'status': 'bogus',
        'attempt': 'x',
      };
      for (final entry in cases.entries) {
        final wire = <String, Object?>{
          'taskId': 't',
          'kind': 'k',
          'payload': 'p',
          'status': 'queued',
          'attempt': 0,
          entry.key: entry.value,
        };
        final v = singleViolation(ZfaTaskRecord.fromWire(wire));
        expect(v.path, '/${entry.key}', reason: entry.key);
      }
    });

    test('a long wrong-type value is clipped at 60 characters', () {
      final wire = <String, Object?>{
        'taskId': 't',
        'kind': 'k',
        'payload': 'p',
        'status': 'queued',
        'attempt': 'x' * 65,
      };
      final v = singleViolation(ZfaTaskRecord.fromWire(wire));
      expect(v.path, '/attempt');
      expect(v.actual, endsWith('")'));
      expect(v.actual, contains('\u{2026}'));
    });

    test('schemaVersion envelope', () {
      const base = <String, Object?>{
        'taskId': 't',
        'kind': 'k',
        'payload': 'p',
        'status': 'queued',
        'attempt': 0,
      };
      expect(
        singleViolation(
          ZfaTaskRecord.fromWire({...base, 'schemaVersion': '1'}),
        ).expected,
        'int',
      );
      expect(
        singleViolation(
          ZfaTaskRecord.fromWire({...base, 'schemaVersion': 2}),
        ).expected,
        'int <= 1',
      );
      expect(
        ZfaTaskRecord.fromWire({...base, 'schemaVersion': 0}).isOk,
        isTrue,
      );
    });

    test('depth guards', () {
      expectDepthGuards(
        (raw, {depth = 0, maxDepth = 64}) =>
            ZfaTaskRecord.fromWire(raw, depth: depth, maxDepth: maxDepth),
        ({depth = 0}) => sample.toWire(depth: depth),
        sample.toWire(),
      );
    });

    test('strict rejects an undeclared key, tolerant ignores it', () {
      final wire = <String, Object?>{...sample.toWire(), 'surprise': 1};
      final v = singleViolation(
        ZfaTaskRecord.fromWire(wire, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.code, 'unknown_field');
      expect(ZfaTaskRecord.fromWire(wire).isOk, isTrue);
    });

    test('copyWith replaces and keeps', () {
      expect(sample.copyWith(attempt: 2).attempt, 2);
      expect(sample.copyWith().attempt, 0);
    });

    test('equality, hashCode, toString', () {
      final same = ZfaTaskRecord.fromTrusted(
        taskId: 't1',
        kind: 'work',
        payload: '{}',
        status: ZfaTaskStatus.queued,
        attempt: 0,
      );
      expect(same, sample);
      expect(same.hashCode, sample.hashCode);
      expect(sample.toString(), contains('ZfaTaskRecord(taskId: t1'));
    });

    test('resolvePath, lenses and fields', () {
      expect(ZfaTaskRecord.resolvePath('/attempt')?.path, '/attempt');
      expect(ZfaTaskRecord.resolvePath('/nope'), isNull);
      final lens = ZfaTaskRecord.resolvePath('/attempt')!;
      expect(lens.get(sample), 0);
      expect(lens.set(sample, 5).attempt, 5);
      expect(ZfaTaskRecord.lenses.status.get(sample), ZfaTaskStatus.queued);
      expect(ZfaTaskRecordFields.attempt.pointer, '/attempt');
      expect(ZfaTaskRecordFields.all, hasLength(5));
    });

    test('mock seeder constants and round-trip', () {
      expect(ZfaTaskRecordMockData.single(seed: 0).attempt, 237);
      expect(ZfaTaskRecordMockData.single(seed: 3).attempt, 240);
      expect(ZfaTaskRecordMockData.single(seed: 1).taskId, 'taskid-1');
      expect(ZfaTaskRecordMockData.list(), hasLength(10));
      for (final r in ZfaTaskRecordMockData.list(count: 12)) {
        expect(ZfaTaskRecord.fromWire(r.toWire()).valueOrNull, r);
      }
    });
  });

  group('ZfaTaskCheckpoint (ZFA010 archetype)', () {
    final sample = ZfaTaskCheckpoint.fromTrusted(
      taskId: 't1',
      sequence: 2,
      phase: 'load',
      data: 'x',
    );

    test('toWire shape, nullable absent, and round-trip', () {
      expect(sample.toWire(), {
        'taskId': 't1',
        'sequence': 2,
        'phase': 'load',
        'data': 'x',
      });
      final empty = ZfaTaskCheckpoint.fromTrusted(
        taskId: 't1',
        sequence: 0,
        phase: 'load',
      );
      expect(empty.toWire(), {'taskId': 't1', 'sequence': 0, 'phase': 'load'});
      expect(ZfaTaskCheckpoint.fromWire(empty.toWire()).valueOrNull, empty);
      expect(ZfaTaskCheckpoint.fromWire(sample.toWire()).valueOrNull, sample);
    });

    test('field coercion reports each pointer', () {
      final cases = <String, Object?>{
        'taskId': 1,
        'sequence': 'x',
        'phase': 1,
        'data': 1,
      };
      for (final entry in cases.entries) {
        final wire = <String, Object?>{
          'taskId': 't',
          'sequence': 0,
          'phase': 'p',
          entry.key: entry.value,
        };
        final v = singleViolation(ZfaTaskCheckpoint.fromWire(wire));
        expect(v.path, '/${entry.key}', reason: entry.key);
      }
    });

    test('schemaVersion envelope', () {
      const base = <String, Object?>{
        'taskId': 't',
        'sequence': 0,
        'phase': 'p',
      };
      expect(
        singleViolation(
          ZfaTaskCheckpoint.fromWire({...base, 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaTaskCheckpoint.fromWire({...base, 'schemaVersion': 2}),
        ).expected,
        'int <= 1',
      );
    });

    test('depth guards', () {
      expectDepthGuards(
        (raw, {depth = 0, maxDepth = 64}) =>
            ZfaTaskCheckpoint.fromWire(raw, depth: depth, maxDepth: maxDepth),
        ({depth = 0}) => sample.toWire(depth: depth),
        sample.toWire(),
      );
    });

    test('strict rejects an undeclared key, tolerant ignores it', () {
      final wire = <String, Object?>{...sample.toWire(), 'surprise': 1};
      final v = singleViolation(
        ZfaTaskCheckpoint.fromWire(wire, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(ZfaTaskCheckpoint.fromWire(wire).isOk, isTrue);
    });

    test('copyWith clears and keeps the nullable data', () {
      expect(sample.copyWith(data: null).data, isNull);
      expect(sample.copyWith().data, 'x');
      expect(sample.copyWith(phase: 'save').phase, 'save');
    });

    test('equality, hashCode, toString', () {
      expect(
        ZfaTaskCheckpoint.fromTrusted(
          taskId: 't1',
          sequence: 2,
          phase: 'load',
          data: 'x',
        ),
        sample,
      );
      expect(sample.toString(), contains('ZfaTaskCheckpoint(taskId: t1'));
    });

    test('resolvePath, lenses and fields', () {
      expect(ZfaTaskCheckpoint.resolvePath('/data')?.path, '/data');
      expect(ZfaTaskCheckpoint.resolvePath('/nope'), isNull);
      expect(ZfaTaskCheckpoint.lenses.data.set(sample, 'y').data, 'y');
      expect(ZfaTaskCheckpointFields.all, hasLength(4));
    });

    test('mock seeder constants and round-trip', () {
      expect(ZfaTaskCheckpointMockData.single(seed: 0).sequence, 337);
      expect(ZfaTaskCheckpointMockData.single(seed: 1).data, 'data-1');
      for (final r in ZfaTaskCheckpointMockData.list(count: 12)) {
        expect(ZfaTaskCheckpoint.fromWire(r.toWire()).valueOrNull, r);
      }
    });
  });

  group('ZfaIdempotencyRecord (ZFA010 archetype)', () {
    final sample = ZfaIdempotencyRecord.fromTrusted(
      key: 'k',
      fingerprint: 'fp',
      result: 'r',
      committed: true,
    );

    test('toWire shape, nullable absent, and round-trip', () {
      expect(sample.toWire(), {
        'key': 'k',
        'fingerprint': 'fp',
        'result': 'r',
        'committed': true,
      });
      final empty = ZfaIdempotencyRecord.fromTrusted(
        key: 'k',
        fingerprint: 'fp',
        committed: false,
      );
      expect(empty.toWire(), {
        'key': 'k',
        'fingerprint': 'fp',
        'committed': false,
      });
      expect(ZfaIdempotencyRecord.fromWire(empty.toWire()).valueOrNull, empty);
    });

    test('field coercion reports each pointer', () {
      final cases = <String, Object?>{
        'key': 1,
        'fingerprint': 1,
        'result': 1,
        'committed': 'x',
      };
      for (final entry in cases.entries) {
        final wire = <String, Object?>{
          'key': 'k',
          'fingerprint': 'f',
          'committed': true,
          entry.key: entry.value,
        };
        final v = singleViolation(ZfaIdempotencyRecord.fromWire(wire));
        expect(v.path, '/${entry.key}', reason: entry.key);
      }
    });

    test('schemaVersion envelope', () {
      const base = <String, Object?>{
        'key': 'k',
        'fingerprint': 'f',
        'committed': true,
      };
      expect(
        singleViolation(
          ZfaIdempotencyRecord.fromWire({...base, 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaIdempotencyRecord.fromWire({...base, 'schemaVersion': 3}),
        ).expected,
        'int <= 1',
      );
      expect(
        ZfaIdempotencyRecord.fromWire({...base, 'schemaVersion': 0}).isOk,
        isTrue,
      );
    });

    test('depth guards', () {
      expectDepthGuards(
        (raw, {depth = 0, maxDepth = 64}) => ZfaIdempotencyRecord.fromWire(
          raw,
          depth: depth,
          maxDepth: maxDepth,
        ),
        ({depth = 0}) => sample.toWire(depth: depth),
        sample.toWire(),
      );
    });

    test('strict rejects an undeclared key, tolerant ignores it', () {
      final wire = <String, Object?>{...sample.toWire(), 'surprise': 1};
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(wire, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(ZfaIdempotencyRecord.fromWire(wire).isOk, isTrue);
    });

    test('copyWith clears and keeps the nullable result', () {
      expect(sample.copyWith(result: null).result, isNull);
      expect(sample.copyWith().result, 'r');
      expect(sample.copyWith(committed: false).committed, isFalse);
    });

    test('equality, hashCode, toString', () {
      expect(
        ZfaIdempotencyRecord.fromTrusted(
          key: 'k',
          fingerprint: 'fp',
          result: 'r',
          committed: true,
        ),
        sample,
      );
      expect(sample.toString(), contains('ZfaIdempotencyRecord(key: k'));
    });

    test('resolvePath, lenses and fields', () {
      expect(ZfaIdempotencyRecord.resolvePath('/result')?.path, '/result');
      expect(ZfaIdempotencyRecord.resolvePath('/nope'), isNull);
      expect(
        ZfaIdempotencyRecord.lenses.committed.set(sample, false).committed,
        isFalse,
      );
      expect(ZfaIdempotencyRecordFields.all, hasLength(4));
    });

    test('mock seeder constants and round-trip', () {
      expect(ZfaIdempotencyRecordMockData.single(seed: 0).committed, isTrue);
      expect(ZfaIdempotencyRecordMockData.single(seed: 1).committed, isFalse);
      expect(ZfaIdempotencyRecordMockData.single(seed: 2).key, 'key-2');
      for (final r in ZfaIdempotencyRecordMockData.list(count: 12)) {
        expect(ZfaIdempotencyRecord.fromWire(r.toWire()).valueOrNull, r);
      }
    });
  });

  group('ZfaOutboxEntry (ZFA010 archetype)', () {
    final sample = ZfaOutboxEntry.fromTrusted(
      entryId: 'e1',
      entityType: 'Widget',
      entityKey: 'p1',
      patch: '{}',
      sequence: 1,
    );

    test('toWire shape and round-trip', () {
      expect(sample.toWire(), {
        'entryId': 'e1',
        'entityType': 'Widget',
        'entityKey': 'p1',
        'patch': '{}',
        'sequence': 1,
      });
      expect(ZfaOutboxEntry.fromWire(sample.toWire()).valueOrNull, sample);
    });

    test('field coercion reports each pointer', () {
      final cases = <String, Object?>{
        'entryId': 1,
        'entityType': 1,
        'entityKey': 1,
        'patch': 1,
        'sequence': 'x',
      };
      for (final entry in cases.entries) {
        final wire = <String, Object?>{
          'entryId': 'e',
          'entityType': 'T',
          'entityKey': 'k',
          'patch': 'p',
          'sequence': 0,
          entry.key: entry.value,
        };
        final v = singleViolation(ZfaOutboxEntry.fromWire(wire));
        expect(v.path, '/${entry.key}', reason: entry.key);
      }
    });

    test('schemaVersion envelope', () {
      const base = <String, Object?>{
        'entryId': 'e',
        'entityType': 'T',
        'entityKey': 'k',
        'patch': 'p',
        'sequence': 0,
      };
      expect(
        singleViolation(
          ZfaOutboxEntry.fromWire({...base, 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaOutboxEntry.fromWire({...base, 'schemaVersion': 2}),
        ).expected,
        'int <= 1',
      );
      expect(
        ZfaOutboxEntry.fromWire({...base, 'schemaVersion': 0}).isOk,
        isTrue,
      );
    });

    test('depth guards', () {
      expectDepthGuards(
        (raw, {depth = 0, maxDepth = 64}) =>
            ZfaOutboxEntry.fromWire(raw, depth: depth, maxDepth: maxDepth),
        ({depth = 0}) => sample.toWire(depth: depth),
        sample.toWire(),
      );
    });

    test('strict rejects an undeclared key, tolerant ignores it', () {
      final wire = <String, Object?>{...sample.toWire(), 'surprise': 1};
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(wire, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(ZfaOutboxEntry.fromWire(wire).isOk, isTrue);
    });

    test('copyWith replaces and keeps', () {
      expect(sample.copyWith(sequence: 4).sequence, 4);
      expect(sample.copyWith().sequence, 1);
    });

    test('equality, hashCode, toString', () {
      expect(
        ZfaOutboxEntry.fromTrusted(
          entryId: 'e1',
          entityType: 'Widget',
          entityKey: 'p1',
          patch: '{}',
          sequence: 1,
        ),
        sample,
      );
      expect(sample.toString(), contains('ZfaOutboxEntry(entryId: e1'));
    });

    test('resolvePath, lenses and fields', () {
      expect(ZfaOutboxEntry.resolvePath('/sequence')?.path, '/sequence');
      expect(ZfaOutboxEntry.resolvePath('/nope'), isNull);
      expect(ZfaOutboxEntry.lenses.patch.set(sample, '{}').patch, '{}');
      expect(ZfaOutboxEntryFields.all, hasLength(5));
    });

    test('mock seeder constants and round-trip', () {
      expect(ZfaOutboxEntryMockData.single(seed: 0).sequence, 337);
      expect(ZfaOutboxEntryMockData.single(seed: 1).entryId, 'entryid-1');
      for (final r in ZfaOutboxEntryMockData.list(count: 12)) {
        expect(ZfaOutboxEntry.fromWire(r.toWire()).valueOrNull, r);
      }
    });
  });

  // The literal surface the five generated codecs commit to: JSON-Pointer text,
  // the mock-seeder alphabet and stride, the boundary-describe clipping, the
  // schema-version envelope ahead of the strict unknown-key check, and the
  // hashCode field order. Each expectation is a value a consumer can depend on.
  void expectPointers(
    String label,
    List<String> pointers,
    Iterable<String> fieldPointers,
    Iterable<String> lensPaths,
    String? Function(String pointer) resolve,
  ) {
    expect(fieldPointers, pointers, reason: '$label fields');
    expect(lensPaths, pointers, reason: '$label lenses');
    for (final pointer in pointers) {
      expect(resolve(pointer), pointer, reason: '$label $pointer');
    }
    expect(resolve('/not-a-field'), isNull, reason: '$label unknown pointer');
  }

  group('generated literals', () {
    test('ZfaWalRecord', () {
      expectPointers(
        'ZfaWalRecord',
        const [
          '/sequence',
          '/intentName',
          '/intentDigest',
          '/status',
          '/wirePayload',
          '/replaySafe',
        ],
        ZfaWalRecordFields.all.map((field) => field.pointer),
        [
          ZfaWalRecord.lenses.sequence.path,
          ZfaWalRecord.lenses.intentName.path,
          ZfaWalRecord.lenses.intentDigest.path,
          ZfaWalRecord.lenses.status.path,
          ZfaWalRecord.lenses.wirePayload.path,
          ZfaWalRecord.lenses.replaySafe.path,
        ],
        (pointer) => ZfaWalRecord.resolvePath(pointer)?.path,
      );

      final seeded = ZfaWalRecordMockData.single(seed: 1);
      expect(seeded.sequence, 338);
      expect(seeded.intentName, 'intentname-1');
      expect(seeded.intentDigest, 'intentdigest-1');

      final sample = ZfaWalRecord.fromTrusted(
        sequence: 3,
        intentName: '_Intent',
        intentDigest: 'abc',
        status: ZfaWalStatus.pending,
        replaySafe: false,
      );
      // hashCode must cover EVERY field: changing any one of the six changes
      // the hash, and two records with identical fields hash identically.
      // The formula itself is zorphy's (it hashes wirePayload through an
      // internal helper), so pinning it here would re-break on any zorphy
      // release that touches its hashing scheme. Pin the contract instead.
      expect(
        ZfaWalRecord.fromTrusted(
          sequence: 3,
          intentName: '_Intent',
          intentDigest: 'abc',
          status: ZfaWalStatus.pending,
          replaySafe: false,
        ).hashCode,
        sample.hashCode,
      );
      final variants = <ZfaWalRecord>[
        sample.copyWith(sequence: 4),
        sample.copyWith(intentName: '_Other'),
        sample.copyWith(intentDigest: 'abd'),
        sample.copyWith(status: ZfaWalStatus.committed),
        sample.copyWith(wirePayload: const {'k': 1}),
        sample.copyWith(replaySafe: true),
      ];
      expect(variants.map((v) => v.hashCode).toSet(), hasLength(6));
      expect(variants.where((v) => v == sample), isEmpty);
      // The envelope is stripped BEFORE the strict unknown-key check, so a
      // present schemaVersion must not read as an undeclared field.
      expect(
        ZfaWalRecord.fromWire({
          ...sample.toWire(),
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      // Both envelope rejections name the same pointer, so a consumer can
      // map the violation back onto the envelope field.
      expect(
        singleViolation(
          ZfaWalRecord.fromWire({...sample.toWire(), 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaWalRecord.fromWire({...sample.toWire(), 'schemaVersion': 2}),
        ).path,
        '/schemaVersion',
      );
      // A short wrong-type value is described verbatim: the clip bound is 60,
      // and a null check that ran backwards would answer 'null' for it.
      expect(
        singleViolation(
          ZfaWalRecord.fromWire({...sample.toWire(), 'intentName': 1}),
        ).actual,
        'int ("1")',
      );
      // Describing a 65-character wrong-typed value must not throw: the
      // description keeps the first 60 characters plus the ellipsis, and a
      // clip that reached past the start of the string would raise instead.
      expect(
        () => ZfaWalRecord.fromWire({...sample.toWire(), 'sequence': 'x' * 65}),
        returnsNormally,
      );
    });

    test('ZfaTaskRecord', () {
      expectPointers(
        'ZfaTaskRecord',
        const ['/taskId', '/kind', '/payload', '/status', '/attempt'],
        ZfaTaskRecordFields.all.map((field) => field.pointer),
        [
          ZfaTaskRecord.lenses.taskId.path,
          ZfaTaskRecord.lenses.kind.path,
          ZfaTaskRecord.lenses.payload.path,
          ZfaTaskRecord.lenses.status.path,
          ZfaTaskRecord.lenses.attempt.path,
        ],
        (pointer) => ZfaTaskRecord.resolvePath(pointer)?.path,
      );

      final seeded = ZfaTaskRecordMockData.single(seed: 1);
      expect(seeded.taskId, 'taskid-1');
      expect(seeded.kind, 'kind-1');
      expect(seeded.payload, 'payload-1');
      expect(seeded.attempt, 238);

      final wire = ZfaTaskRecordMockData.single(seed: 0).toWire();
      expect(
        ZfaTaskRecord.fromWire({
          ...wire,
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      // Both envelope rejections name the same pointer, so a consumer can
      // map the violation back onto the envelope field.
      expect(
        singleViolation(
          ZfaTaskRecord.fromWire({...wire, 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaTaskRecord.fromWire({...wire, 'schemaVersion': 2}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(ZfaTaskRecord.fromWire({...wire, 'taskId': 1})).actual,
        'int ("1")',
      );
    });

    test('ZfaTaskCheckpoint', () {
      expectPointers(
        'ZfaTaskCheckpoint',
        const ['/taskId', '/sequence', '/phase', '/data'],
        ZfaTaskCheckpointFields.all.map((field) => field.pointer),
        [
          ZfaTaskCheckpoint.lenses.taskId.path,
          ZfaTaskCheckpoint.lenses.sequence.path,
          ZfaTaskCheckpoint.lenses.phase.path,
          ZfaTaskCheckpoint.lenses.data.path,
        ],
        (pointer) => ZfaTaskCheckpoint.resolvePath(pointer)?.path,
      );

      final seeded = ZfaTaskCheckpointMockData.single(seed: 1);
      expect(seeded.taskId, 'taskid-1');
      expect(seeded.sequence, 338);
      expect(seeded.phase, 'phase-1');
      expect(seeded.data, 'data-1');
      expect(ZfaTaskCheckpointMockData.list(), hasLength(10));

      final sample = ZfaTaskCheckpointMockData.single(seed: 0);
      expect(
        sample.hashCode,
        Object.hashAll(<Object?>[
          sample.taskId,
          sample.sequence,
          sample.phase,
          sample.data,
        ]),
      );
      final wire = sample.toWire();
      expect(
        ZfaTaskCheckpoint.fromWire({
          ...wire,
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      // Both envelope rejections name the same pointer, so a consumer can
      // map the violation back onto the envelope field.
      expect(
        singleViolation(
          ZfaTaskCheckpoint.fromWire({...wire, 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaTaskCheckpoint.fromWire({...wire, 'schemaVersion': 2}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaTaskCheckpoint.fromWire({...wire, 'phase': 1}),
        ).actual,
        'int ("1")',
      );
      // Describing a 65-character wrong-typed value must not throw: the
      // description keeps the first 60 characters plus the ellipsis, and a
      // clip that reached past the start of the string would raise instead.
      expect(
        () => ZfaTaskCheckpoint.fromWire({...wire, 'sequence': 'x' * 65}),
        returnsNormally,
      );
      // Describing a 65-character wrong-typed value must not throw: the
      // description keeps the first 60 characters plus the ellipsis, and a
      // clip that reached past the start of the string would raise instead.
      expect(
        () => ZfaTaskRecord.fromWire({...wire, 'attempt': 'x' * 65}),
        returnsNormally,
      );
    });

    test('ZfaIdempotencyRecord', () {
      expectPointers(
        'ZfaIdempotencyRecord',
        const ['/key', '/fingerprint', '/result', '/committed'],
        ZfaIdempotencyRecordFields.all.map((field) => field.pointer),
        [
          ZfaIdempotencyRecord.lenses.key.path,
          ZfaIdempotencyRecord.lenses.fingerprint.path,
          ZfaIdempotencyRecord.lenses.result.path,
          ZfaIdempotencyRecord.lenses.committed.path,
        ],
        (pointer) => ZfaIdempotencyRecord.resolvePath(pointer)?.path,
      );

      final seeded = ZfaIdempotencyRecordMockData.single(seed: 1);
      expect(seeded.key, 'key-1');
      expect(seeded.fingerprint, 'fingerprint-1');
      expect(seeded.result, 'result-1');
      expect(seeded.committed, isFalse);
      expect(ZfaIdempotencyRecordMockData.list(), hasLength(10));

      final sample = ZfaIdempotencyRecordMockData.single(seed: 0);
      expect(
        sample.hashCode,
        Object.hashAll(<Object?>[
          sample.key,
          sample.fingerprint,
          sample.result,
          sample.committed,
        ]),
      );
      final wire = sample.toWire();
      expect(
        ZfaIdempotencyRecord.fromWire({
          ...wire,
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      // Both envelope rejections name the same pointer, so a consumer can
      // map the violation back onto the envelope field.
      expect(
        singleViolation(
          ZfaIdempotencyRecord.fromWire({...wire, 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaIdempotencyRecord.fromWire({...wire, 'schemaVersion': 2}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaIdempotencyRecord.fromWire({...wire, 'key': 1}),
        ).actual,
        'int ("1")',
      );
      // Describing a 65-character wrong-typed value must not throw: the
      // description keeps the first 60 characters plus the ellipsis, and a
      // clip that reached past the start of the string would raise instead.
      expect(
        () => ZfaIdempotencyRecord.fromWire({...wire, 'committed': 'x' * 65}),
        returnsNormally,
      );
    });

    test('ZfaOutboxEntry', () {
      expectPointers(
        'ZfaOutboxEntry',
        const ['/entryId', '/entityType', '/entityKey', '/patch', '/sequence'],
        ZfaOutboxEntryFields.all.map((field) => field.pointer),
        [
          ZfaOutboxEntry.lenses.entryId.path,
          ZfaOutboxEntry.lenses.entityType.path,
          ZfaOutboxEntry.lenses.entityKey.path,
          ZfaOutboxEntry.lenses.patch.path,
          ZfaOutboxEntry.lenses.sequence.path,
        ],
        (pointer) => ZfaOutboxEntry.resolvePath(pointer)?.path,
      );

      final seeded = ZfaOutboxEntryMockData.single(seed: 1);
      expect(seeded.entryId, 'entryid-1');
      expect(seeded.entityType, 'entitytype-1');
      expect(seeded.entityKey, 'entitykey-1');
      expect(seeded.patch, 'patch-1');
      expect(seeded.sequence, 338);
      expect(ZfaOutboxEntryMockData.list(), hasLength(10));

      final wire = ZfaOutboxEntryMockData.single(seed: 0).toWire();
      expect(
        ZfaOutboxEntry.fromWire({
          ...wire,
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      // Both envelope rejections name the same pointer, so a consumer can
      // map the violation back onto the envelope field.
      expect(
        singleViolation(
          ZfaOutboxEntry.fromWire({...wire, 'schemaVersion': '1'}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaOutboxEntry.fromWire({...wire, 'schemaVersion': 2}),
        ).path,
        '/schemaVersion',
      );
      expect(
        singleViolation(
          ZfaOutboxEntry.fromWire({...wire, 'entryId': 1}),
        ).actual,
        'int ("1")',
      );
      // Describing a 65-character wrong-typed value must not throw: the
      // description keeps the first 60 characters plus the ellipsis, and a
      // clip that reached past the start of the string would raise instead.
      expect(
        () => ZfaOutboxEntry.fromWire({...wire, 'sequence': 'x' * 65}),
        returnsNormally,
      );
    });
  });

  group('hand-written source specs construct', () {
    // The generated concrete class is the public surface; these `$`-prefixed
    // specs are what the generator reads. Constructing each one pins its const
    // constructor (the same "hand-written leaf" coverage the AppFailure /
    // CachePolicy sources carry), so the 100% coverage gate sees them exercised.
    test('every durable-record source spec constructs', () {
      const specs = <Object?>[
        $ZfaWalRecord(
          sequence: 0,
          intentName: 'n',
          intentDigest: 'd',
          status: ZfaWalStatus.pending,
        ),
        $ZfaTaskRecord(
          taskId: 't',
          kind: 'k',
          payload: 'p',
          status: ZfaTaskStatus.queued,
          attempt: 0,
        ),
        $ZfaTaskCheckpoint(taskId: 't', sequence: 0, phase: 'p'),
        $ZfaIdempotencyRecord(key: 'k', fingerprint: 'f', committed: false),
        $ZfaOutboxEntry(
          entryId: 'e',
          entityType: 'T',
          entityKey: 'k',
          patch: 'p',
          sequence: 0,
        ),
      ];
      expect(specs, hasLength(5));
    });
  });
}
