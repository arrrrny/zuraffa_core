import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/idempotency/zfa_idempotency_store.dart';

/// ZFC-017 ledger row — the kill set that lets the generated
/// `zfa_idempotency_store.zorphy.dart` hold 100% mutation coverage.
///
/// The generated wire surface (boundary codec, typed lenses, field descriptors,
/// copyWith sentinels and mock seeder) had full LINE coverage but no value
/// assertions, so its mutants survived. Every expectation below is a value a
/// consumer can depend on, so the row kills the mutants rather than excluding
/// them.
void main() {
  FieldViolation singleViolation(ZorphyBoundaryResult<Object?> result) {
    final err = result as BoundaryErr<Object?>;
    expect(err.violations, hasLength(1));
    return err.violations.single;
  }

  Map<String, Object?> validWire({
    int? lease = 5000,
    int? completed = 4500,
    Map<String, Object?>? wireOutput = const <String, Object?>{'ok': true},
    Map<String, Object?>? partialOutput = const <String, Object?>{'step': 1},
  }) => <String, Object?>{
    'requestId': 'req-1',
    'ownerId': 'worker-1',
    'leaseExpiresAtMillis': lease,
    'status': 'inFlight',
    'replayPolicy': 'safe',
    'wireOutput': ?wireOutput,
    'partialOutput': ?partialOutput,
    'completedAtMillis': ?completed,
  };

  ZfaIdempotencyRecord trusted({
    int? lease = 5000,
    int? completed = 4500,
    Map<String, Object?>? wireOutput = const <String, Object?>{'ok': true},
    Map<String, Object?>? partialOutput = const <String, Object?>{'step': 1},
  }) => ZfaIdempotencyRecord.fromTrusted(
    requestId: 'req-1',
    ownerId: 'worker-1',
    leaseExpiresAtMillis: lease ?? 0,
    status: ZfaIdempotencyStatus.inFlight,
    replayPolicy: ZfaReplayPolicy.safe,
    wireOutput: wireOutput,
    partialOutput: partialOutput,
    completedAtMillis: completed,
  );

  group('schemaVersion envelope', () {
    test('absent schemaVersion => 1, decodes', () {
      expect(ZfaIdempotencyRecord.fromWire(validWire()).isOk, isTrue);
    });

    test('non-int schemaVersion reports /schemaVersion', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'schemaVersion': '1',
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
    });

    test('schemaVersion > current reports int <= 1', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'schemaVersion': 2,
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
    });

    test('schemaVersion < 1 is a no-op and decodes', () {
      expect(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'schemaVersion': 0,
        }).isOk,
        isTrue,
      );
    });

    test('strict strips schemaVersion: 1, not unknown', () {
      expect(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });
  });

  group('depth guard', () {
    test('fromWire refuses depth beyond maxDepth', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(validWire(), depth: 65, maxDepth: 64),
      );
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('depth == maxDepth still decodes, default is 64', () {
      expect(
        ZfaIdempotencyRecord.fromWire(validWire(), depth: 64).isOk,
        isTrue,
      );
      expect(
        ZfaIdempotencyRecord.fromWire(validWire(), depth: 65).isOk,
        isFalse,
      );
      expect(
        ZfaIdempotencyRecord.fromWire(
          validWire(),
        ).fold((_) => 'default-ok', (_) => 'default-err'),
        'default-ok',
      );
    });

    test('toWire throws the guarded message past maxDepth', () {
      expect(
        () => trusted().toWire(depth: 65),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains(
              'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
              'ZfaIdempotencyRecord',
            ),
          ),
        ),
      );
      expect(() => trusted().toWire(depth: 64), returnsNormally);
    });
  });

  group('strict mode rejects undeclared keys', () {
    test('tolerant mode ignores them', () {
      expect(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'surprise': 1,
        }).isOk,
        isTrue,
      );
    });

    test('strict mode reports the escaped pointer', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.expected, 'a declared field');
      expect(v.actual, 'unknown key');
      expect(v.code, 'unknown_field');
    });

    test('strict mode accepts the declared field set', () {
      expect(
        ZfaIdempotencyRecord.fromWire(
          validWire(),
          mode: ZorphyWireMode.strict,
        ).isOk,
        isTrue,
      );
    });
  });

  group('field coercion violations', () {
    test('a non-string requestId reports /requestId', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'requestId': 7,
        }),
      );
      expect(v.path, '/requestId');
      expect(v.expected, 'String');
      expect(v.actual, 'int ("7")');
    });

    test('a missing ownerId reports the type as null', () {
      final wire = validWire()..remove('ownerId');
      final v = singleViolation(ZfaIdempotencyRecord.fromWire(wire));
      expect(v.path, '/ownerId');
      expect(v.actual, 'null');
    });

    test('a non-int lease reports /leaseExpiresAtMillis', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'leaseExpiresAtMillis': 'soon',
        }),
      );
      expect(v.path, '/leaseExpiresAtMillis');
      expect(v.expected, 'int');
    });

    test('an unknown status reports /status with the enum text', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'status': 'bogus',
        }),
      );
      expect(v.path, '/status');
      expect(v.actual, 'String ("bogus")');
    });

    test('an unknown replayPolicy reports /replayPolicy', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'replayPolicy': 'bogus',
        }),
      );
      expect(v.path, '/replayPolicy');
    });

    test('a non-map wireOutput reports /wireOutput', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'wireOutput': 5,
        }),
      );
      expect(v.path, '/wireOutput');
      expect(v.expected, 'Map<String, Object?>');
    });

    test('a non-int completedAtMillis reports /completedAtMillis', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'completedAtMillis': 'nope',
        }),
      );
      expect(v.path, '/completedAtMillis');
      expect(v.expected, 'int');
    });

    test('a non-map partialOutput reports /partialOutput', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'partialOutput': 5,
        }),
      );
      expect(v.path, '/partialOutput');
      expect(v.expected, 'Map<String, Object?>');
    });
  });

  group('violation text is clipped at 60 characters', () {
    test('an over-long actual value is clipped with an ellipsis', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...validWire(),
          'leaseExpiresAtMillis': 'x' * 65,
        }),
      );
      expect(v.path, '/leaseExpiresAtMillis');
      expect(v.actual, endsWith('\u{2026}")'));
      expect(v.actual, contains('x' * 60));
    });
  });

  group('map decoding keeps explicit nulls', () {
    test('a null entry inside wireOutput is preserved', () {
      final result = ZfaIdempotencyRecord.fromWire(
        validWire(wireOutput: const <String, Object?>{'a': null, 'b': 1}),
      );
      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.wireOutput, <String, Object?>{
        'a': null,
        'b': 1,
      });
    });
  });

  group('toWire shapes', () {
    test('absent optional fields are not written back as null', () {
      expect(
        trusted(
          wireOutput: null,
          partialOutput: null,
          completed: null,
        ).toWire(),
        <String, Object?>{
          'requestId': 'req-1',
          'ownerId': 'worker-1',
          'leaseExpiresAtMillis': 5000,
          'status': 'inFlight',
          'replayPolicy': 'safe',
        },
      );
    });

    test('present optional fields are written', () {
      final wire = trusted().toWire();
      expect(wire['wireOutput'], <String, Object?>{'ok': true});
      expect(wire['partialOutput'], <String, Object?>{'step': 1});
      expect(wire['completedAtMillis'], 4500);
    });

    test('fromJson / toJson round-trip through the wire', () {
      final value = trusted();
      final back = ZfaIdempotencyRecord.fromJson(value.toJson());
      expect(back.valueOrNull, value);
    });
  });

  group('pointer resolution', () {
    test('every declared pointer resolves, unknown ones do not', () {
      for (final pointer in <String>[
        '/requestId',
        '/ownerId',
        '/leaseExpiresAtMillis',
        '/status',
        '/replayPolicy',
        '/wireOutput',
        '/partialOutput',
        '/completedAtMillis',
      ]) {
        final lens = ZfaIdempotencyRecord.resolvePath(pointer);
        expect(lens, isNotNull, reason: pointer);
        expect(lens!.path, pointer);
      }
      expect(ZfaIdempotencyRecord.resolvePath('/bogus'), isNull);
      expect(ZfaIdempotencyRecord.resolvePath('requestId'), isNull);
      expect(ZfaIdempotencyRecord.resolvePath(''), isNull);
    });

    test('the requestId lens reads and writes', () {
      final lens = ZfaIdempotencyRecord.resolvePath('/requestId')!;
      final record = trusted();
      expect(lens.get(record), 'req-1');
      expect(lens.set(record, 'req-2').requestId, 'req-2');
    });
  });

  group('typed lenses and field descriptors', () {
    test('each lens carries its own JSON-Pointer path and round-trips', () {
      final record = trusted();
      expect(ZfaIdempotencyRecord.lenses.requestId.path, '/requestId');
      expect(ZfaIdempotencyRecord.lenses.ownerId.path, '/ownerId');
      expect(
        ZfaIdempotencyRecord.lenses.leaseExpiresAtMillis.path,
        '/leaseExpiresAtMillis',
      );
      expect(ZfaIdempotencyRecord.lenses.status.path, '/status');
      expect(ZfaIdempotencyRecord.lenses.replayPolicy.path, '/replayPolicy');
      expect(ZfaIdempotencyRecord.lenses.wireOutput.path, '/wireOutput');
      expect(ZfaIdempotencyRecord.lenses.partialOutput.path, '/partialOutput');
      expect(
        ZfaIdempotencyRecord.lenses.completedAtMillis.path,
        '/completedAtMillis',
      );
      expect(ZfaIdempotencyRecord.lenses.requestId.get(record), 'req-1');
      expect(
        ZfaIdempotencyRecord.lenses.leaseExpiresAtMillis
            .set(record, 9000)
            .leaseExpiresAtMillis,
        9000,
      );
      expect(
        ZfaIdempotencyRecord.lenses.status
            .set(record, ZfaIdempotencyStatus.committed)
            .status,
        ZfaIdempotencyStatus.committed,
      );
      expect(
        ZfaIdempotencyRecord.lenses.replayPolicy
            .set(record, ZfaReplayPolicy.unsafe)
            .replayPolicy,
        ZfaReplayPolicy.unsafe,
      );
    });

    test('field descriptors name, key and point at the same field', () {
      expect(ZfaIdempotencyRecordFields.requestId.name, 'requestId');
      expect(ZfaIdempotencyRecordFields.requestId.jsonKey, 'requestId');
      expect(ZfaIdempotencyRecordFields.requestId.pointer, '/requestId');
      expect(
        ZfaIdempotencyRecordFields.leaseExpiresAtMillis.pointer,
        '/leaseExpiresAtMillis',
      );
      expect(ZfaIdempotencyRecordFields.status.jsonKey, 'status');
      expect(ZfaIdempotencyRecordFields.all, hasLength(8));
      expect(
        ZfaIdempotencyRecordFields.all.map((f) => f.pointer).toList(),
        <String>[
          '/requestId',
          '/ownerId',
          '/leaseExpiresAtMillis',
          '/status',
          '/replayPolicy',
          '/wireOutput',
          '/partialOutput',
          '/completedAtMillis',
        ],
      );
    });
  });

  group('copyWith sentinel', () {
    test('required fields are replaceable', () {
      final record = trusted();
      expect(record.copyWith(requestId: 'req-9').requestId, 'req-9');
      expect(record.copyWith(ownerId: 'worker-9').ownerId, 'worker-9');
      expect(record.copyWith(leaseExpiresAtMillis: 1).leaseExpiresAtMillis, 1);
      expect(
        record.copyWith(status: ZfaIdempotencyStatus.committed).status,
        ZfaIdempotencyStatus.committed,
      );
      expect(
        record.copyWith(replayPolicy: ZfaReplayPolicy.unsafe).replayPolicy,
        ZfaReplayPolicy.unsafe,
      );
      expect(record.copyWith().requestId, 'req-1');
    });

    test('omitting a nullable field keeps it; an explicit null clears it', () {
      final record = trusted();
      expect(record.copyWith().wireOutput, <String, Object?>{'ok': true});
      expect(record.copyWith(wireOutput: null).wireOutput, isNull);
      expect(record.copyWith().partialOutput, <String, Object?>{'step': 1});
      expect(record.copyWith(partialOutput: null).partialOutput, isNull);
      expect(record.copyWith().completedAtMillis, 4500);
      expect(
        record.copyWith(completedAtMillis: null).completedAtMillis,
        isNull,
      );
      expect(
        record.copyWith(wireOutput: <String, Object?>{'x': 1}).wireOutput,
        <String, Object?>{'x': 1},
      );
    });
  });

  group('mock seeder constants', () {
    test('lease seeds offset from 427 and completed from 396', () {
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 0).leaseExpiresAtMillis,
        427,
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 3).leaseExpiresAtMillis,
        430,
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 0).completedAtMillis,
        396,
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 5).completedAtMillis,
        401,
      );
    });

    test('ids seed from the index', () {
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 2).requestId,
        'requestid-2',
      );
      expect(ZfaIdempotencyRecordMockData.single(seed: 2).ownerId, 'ownerid-2');
    });

    test('status and replayPolicy rotate through their values', () {
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 0).status,
        ZfaIdempotencyStatus.inFlight,
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 1).status,
        ZfaIdempotencyStatus.committed,
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 0).replayPolicy,
        ZfaReplayPolicy.safe,
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 1).replayPolicy,
        ZfaReplayPolicy.unsafe,
      );
    });

    test('list defaults to ten entries and honours a count', () {
      expect(ZfaIdempotencyRecordMockData.list(), hasLength(10));
      expect(ZfaIdempotencyRecordMockData.list(count: 3), hasLength(3));
      expect(ZfaIdempotencyRecordMockData.list(count: 0), isEmpty);
    });

    test('every mock value round-trips through the wire', () {
      for (final record in ZfaIdempotencyRecordMockData.list(count: 12)) {
        final back = ZfaIdempotencyRecord.fromWire(record.toWire());
        expect(back.valueOrNull, record);
      }
    });
  });
}
