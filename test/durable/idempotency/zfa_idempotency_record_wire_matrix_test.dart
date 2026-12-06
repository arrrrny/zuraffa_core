import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
// The generated field/seed companions are deliberately outside `durable.dart`'s
// `show` allowlist (AGENTS.md rule 2 — the public surface is pinned), so the
// kill set reaches them through the library they are generated into, exactly as
// the release gates reach their subjects.
import 'package:zuraffa_core/src/durable/idempotency/zfa_idempotency_store.dart'
    show ZfaIdempotencyRecordFields, ZfaIdempotencyRecordMockData;

// ZFC-017 ledger row — the kill set that lets
// `zfa_idempotency_store.zorphy.dart` enter `mutation-scope.xml`
// (zuraffa_core#114).
//
// The generated wire surface of `ZfaIdempotencyRecord` had 100% LINE coverage
// and 98 surviving mutants: the JSON-Pointer literals (`'/requestId'` ->
// `'*requestId'`, `builtin.arith.div`) on the decode paths, lens paths, field
// pointers and `resolvePath` switch keys; the `maxDepth = 64` defaults and the
// `max_depth_exceeded` message; the schemaVersion ladder; the strict-mode
// `unknown_field` rejection; the nullable-optional branches on both the decode
// and the encode side; the map-element null branch; the `_boundaryDescribe`
// clipping; the mock-seeder constants; and the `violations.add(...)` deletions
// (`builtin.function.removeVoidCall*`).
//
// Every expectation below is a value a lease holder can depend on, so the row
// kills the mutants rather than excluding them.
void main() {
  ZfaIdempotencyRecord record({
    String requestId = 'request',
    String ownerId = 'owner',
    int leaseExpiresAtMillis = 1000,
    ZfaIdempotencyStatus status = ZfaIdempotencyStatus.inFlight,
    ZfaReplayPolicy replayPolicy = ZfaReplayPolicy.safe,
    Map<String, Object?>? wireOutput = const <String, Object?>{'k': 'v'},
    Map<String, Object?>? partialOutput = const <String, Object?>{'p': 1},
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

  Map<String, Object?> wire() => record().toWire();

  /// The single violation of a boundary error, failing when the result is not an
  /// error or carries a different number of violations.
  FieldViolation singleViolation(
    ZorphyBoundaryResult<ZfaIdempotencyRecord> result,
  ) {
    final err = result as BoundaryErr<ZfaIdempotencyRecord>;
    expect(err.violations, hasLength(1));
    return err.violations.single;
  }

  /// The writable field names, in declaration order, with a value of a kind each
  /// field's own boundary check must reject.
  const wrongKinds = <String, Object?>{
    'requestId': 7,
    'ownerId': 7,
    'leaseExpiresAtMillis': 'soon',
    'status': 7,
    'replayPolicy': 7,
    'wireOutput': 'nope',
    'partialOutput': 'nope',
    'completedAtMillis': 'soon',
  };

  group('schemaVersion ladder', () {
    test('a non-int schemaVersion is a violation at the version pointer', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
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
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': 2,
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
      expect(v.actual, 'int ("2")');
    });

    test('a schemaVersion at the ceiling decodes and is stripped', () {
      final result = ZfaIdempotencyRecord.fromWire(<String, Object?>{
        ...wire(),
        'schemaVersion': 1,
      }, mode: ZorphyWireMode.strict);
      // Strict mode proves the key was REMOVED before the unknown-key pass.
      expect(
        result.fold<Object?>((value) => value, (failure) => failure),
        record(),
      );
    });

    test('a schemaVersion below 1 is tolerated as a legacy record', () {
      expect(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': 0,
        }).isOk,
        isTrue,
      );
    });
  });

  group('decode depth guard', () {
    test('a depth past the ceiling fails closed at the root pointer', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(wire(), depth: 65),
      );
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('a depth exactly at the ceiling still decodes', () {
      expect(ZfaIdempotencyRecord.fromWire(wire(), depth: 64).isOk, isTrue);
    });

    test('a caller-supplied maxDepth is the ceiling that is reported', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(wire(), depth: 3, maxDepth: 2),
      );
      expect(v.expected, 'depth <= 2');
      expect(v.actual, 'depth 3');
    });
  });

  group('strict wire mode', () {
    test('an undeclared key is reported at its own pointer', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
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
        ZfaIdempotencyRecord.fromWire(wire(), mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('tolerant mode drops an undeclared key without complaining', () {
      final result = ZfaIdempotencyRecord.fromWire(<String, Object?>{
        ...wire(),
        'surprise': 1,
      });
      expect(
        result.fold<Object?>((value) => value, (failure) => failure),
        record(),
      );
    });
  });

  group('field boundary', () {
    for (final entry in wrongKinds.entries) {
      test('a mistyped ${entry.key} is a violation at its pointer', () {
        final v = singleViolation(
          ZfaIdempotencyRecord.fromWire(<String, Object?>{
            ...wire(),
            entry.key: entry.value,
          }),
        );
        expect(v.path, '/${entry.key}');
      });
    }

    test('a mistyped field reports its runtime type and value text', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...wire(),
          'leaseExpiresAtMillis': 'soon',
        }),
      );
      expect(v.expected, 'int');
      expect(v.actual, 'String ("soon")');
    });

    test('a long value is clipped to sixty characters plus an ellipsis', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...wire(),
          'leaseExpiresAtMillis': 'x' * 65,
        }),
      );
      expect(v.actual, 'String ("${'x' * 60}\u{2026}")');
    });

    test('a mistyped status names the accepted enum values', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...wire(),
          'status': 'nope',
        }),
      );
      expect(v.path, '/status');
      expect(v.expected, 'one of: inFlight, committed');
      expect(v.actual, 'String ("nope")');
    });

    test('a mistyped replayPolicy names the accepted enum values', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...wire(),
          'replayPolicy': 'nope',
        }),
      );
      expect(v.path, '/replayPolicy');
      expect(v.expected, 'one of: safe, unsafe');
    });

    test('a null element inside an output map survives the decode', () {
      final result = ZfaIdempotencyRecord.fromWire(<String, Object?>{
        ...wire(),
        'wireOutput': <String, Object?>{'n': null, 'k': 'v'},
        'partialOutput': <String, Object?>{'n': null, 'p': 1},
      });
      final decoded = result.fold<ZfaIdempotencyRecord?>((v) => v, (_) => null);
      expect(decoded!.wireOutput, <String, Object?>{'n': null, 'k': 'v'});
      expect(decoded.partialOutput, <String, Object?>{'n': null, 'p': 1});
    });

    test('an absent optional decodes to null rather than a violation', () {
      final result = ZfaIdempotencyRecord.fromWire(<String, Object?>{
        ...wire(),
        'wireOutput': null,
        'partialOutput': null,
        'completedAtMillis': null,
      });
      final decoded = result.fold<ZfaIdempotencyRecord?>((v) => v, (_) => null);
      expect(decoded!.wireOutput, isNull);
      expect(decoded.partialOutput, isNull);
      expect(decoded.completedAtMillis, isNull);
    });

    test('a non-map output is a violation at its pointer', () {
      final v = singleViolation(
        ZfaIdempotencyRecord.fromWire(<String, Object?>{
          ...wire(),
          'partialOutput': 'nope',
        }),
      );
      expect(v.path, '/partialOutput');
      expect(v.expected, 'Map<String, Object?>');
      expect(v.actual, 'String ("nope")');
    });
  });

  group('toWire', () {
    test('every populated field is encoded, enums by name', () {
      expect(record(completedAtMillis: 2000).toWire(), <String, Object?>{
        'requestId': 'request',
        'ownerId': 'owner',
        'leaseExpiresAtMillis': 1000,
        'status': 'inFlight',
        'replayPolicy': 'safe',
        'wireOutput': <String, Object?>{'k': 'v'},
        'partialOutput': <String, Object?>{'p': 1},
        'completedAtMillis': 2000,
      });
    });

    test('a null optional is omitted from the wire form', () {
      final encoded = record(
        wireOutput: null,
        partialOutput: null,
        completedAtMillis: null,
      ).toWire();
      expect(encoded.containsKey('wireOutput'), isFalse);
      expect(encoded.containsKey('partialOutput'), isFalse);
      expect(encoded.containsKey('completedAtMillis'), isFalse);
    });

    test('a depth past the ceiling throws the guarded message', () {
      expect(
        () => record().toWire(depth: 65),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
                'ZfaIdempotencyRecord',
          ),
        ),
      );
    });

    test('the default ceiling is 64', () {
      expect(() => record().toWire(depth: 64), returnsNormally);
      expect(() => record().toWire(depth: 65), throwsStateError);
    });

    test('toJson is the wire form', () {
      expect(record().toJson(), wire());
      expect(
        ZfaIdempotencyRecord.fromJson(
          record().toJson(),
        ).fold<Object?>((value) => value, (failure) => failure),
        record(),
      );
    });
  });

  group('copyWith', () {
    test('an empty copyWith keeps every field, null optionals included', () {
      expect(record().copyWith(), record());
      final bare = record(
        wireOutput: null,
        partialOutput: null,
        completedAtMillis: null,
      );
      expect(bare.copyWith(), bare);
    });

    test('an explicit null clears a nullable field', () {
      expect(record().copyWith(wireOutput: null).wireOutput, isNull);
      expect(record().copyWith(partialOutput: null).partialOutput, isNull);
      expect(
        record().copyWith(completedAtMillis: null).completedAtMillis,
        isNull,
      );
      expect(
        record(completedAtMillis: 5).copyWith(completedAtMillis: null),
        isNot(record(completedAtMillis: 5)),
      );
    });

    test('each field is replaceable on its own', () {
      expect(record().copyWith(requestId: 'r2').requestId, 'r2');
      expect(record().copyWith(ownerId: 'o2').ownerId, 'o2');
      expect(
        record().copyWith(leaseExpiresAtMillis: 2).leaseExpiresAtMillis,
        2,
      );
      expect(
        record().copyWith(status: ZfaIdempotencyStatus.committed).status,
        ZfaIdempotencyStatus.committed,
      );
      expect(
        record().copyWith(replayPolicy: ZfaReplayPolicy.unsafe).replayPolicy,
        ZfaReplayPolicy.unsafe,
      );
      expect(
        record()
            .copyWith(wireOutput: const <String, Object?>{'x': 1})
            .wireOutput,
        <String, Object?>{'x': 1},
      );
      expect(
        record().copyWith(completedAtMillis: 9),
        record(completedAtMillis: 9),
      );
    });
  });

  group('resolvePath', () {
    for (final field in wrongKinds.keys) {
      test('a /\$field pointer resolves to a lens that names it', () {
        final lens = ZfaIdempotencyRecord.resolvePath('/$field');
        expect(lens, isNotNull);
        expect(lens!.path, '/$field');
      });
    }

    test('an undeclared pointer resolves to null', () {
      expect(ZfaIdempotencyRecord.resolvePath('/nope'), isNull);
    });

    test('a resolved lens reads and writes through copyWith', () {
      final lens = ZfaIdempotencyRecord.resolvePath('/ownerId')!;
      expect(lens.get(record()), 'owner');
      expect(lens.set(record(), 'other'), record(ownerId: 'other'));
    });
  });

  group('lenses', () {
    test('one lens per writable field, each naming its pointer', () {
      expect(
        <String>[
          ZfaIdempotencyRecord.lenses.requestId.path,
          ZfaIdempotencyRecord.lenses.ownerId.path,
          ZfaIdempotencyRecord.lenses.leaseExpiresAtMillis.path,
          ZfaIdempotencyRecord.lenses.status.path,
          ZfaIdempotencyRecord.lenses.replayPolicy.path,
          ZfaIdempotencyRecord.lenses.wireOutput.path,
          ZfaIdempotencyRecord.lenses.partialOutput.path,
          ZfaIdempotencyRecord.lenses.completedAtMillis.path,
        ],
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

    test('a typed lens reads and writes only its own field', () {
      expect(ZfaIdempotencyRecord.lenses.requestId.get(record()), 'request');
      expect(
        ZfaIdempotencyRecord.lenses.requestId.set(record(), 'r2'),
        record(requestId: 'r2'),
      );
      expect(
        ZfaIdempotencyRecord.lenses.status.set(
          record(),
          ZfaIdempotencyStatus.committed,
        ),
        record(status: ZfaIdempotencyStatus.committed),
      );
    });
  });

  group('fields', () {
    test('one descriptor per field, each naming its pointer and wire key', () {
      const pointers = <String>[
        '/requestId',
        '/ownerId',
        '/leaseExpiresAtMillis',
        '/status',
        '/replayPolicy',
        '/wireOutput',
        '/partialOutput',
        '/completedAtMillis',
      ];
      const names = <String>[
        'requestId',
        'ownerId',
        'leaseExpiresAtMillis',
        'status',
        'replayPolicy',
        'wireOutput',
        'partialOutput',
        'completedAtMillis',
      ];
      expect(<String>[
        ZfaIdempotencyRecordFields.requestId.pointer,
        ZfaIdempotencyRecordFields.ownerId.pointer,
        ZfaIdempotencyRecordFields.leaseExpiresAtMillis.pointer,
        ZfaIdempotencyRecordFields.status.pointer,
        ZfaIdempotencyRecordFields.replayPolicy.pointer,
        ZfaIdempotencyRecordFields.wireOutput.pointer,
        ZfaIdempotencyRecordFields.partialOutput.pointer,
        ZfaIdempotencyRecordFields.completedAtMillis.pointer,
      ], pointers);
      expect(
        ZfaIdempotencyRecordFields.all.map((field) => field.pointer),
        pointers,
      );
      expect(ZfaIdempotencyRecordFields.all.map((field) => field.name), names);
      expect(
        ZfaIdempotencyRecordFields.all.map((field) => field.jsonKey),
        names,
      );
    });

    test('a descriptor reads and writes its own field', () {
      expect(ZfaIdempotencyRecordFields.ownerId.get(record()), 'owner');
      expect(
        ZfaIdempotencyRecordFields.leaseExpiresAtMillis.set(record(), 5),
        record(leaseExpiresAtMillis: 5),
      );
      expect(
        ZfaIdempotencyRecordFields.replayPolicy.asObject.set(
          record(),
          ZfaReplayPolicy.unsafe,
        ),
        record(replayPolicy: ZfaReplayPolicy.unsafe),
      );
    });
  });

  group('mock seeder', () {
    test('the seed rotates both timestamp fields past their offsets', () {
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 0).leaseExpiresAtMillis,
        427,
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 5).leaseExpiresAtMillis,
        432,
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

    test('the seed labels every dashed string field', () {
      final seeded = ZfaIdempotencyRecordMockData.single(seed: 5);
      expect(seeded.requestId, 'requestid-5');
      expect(seeded.ownerId, 'ownerid-5');
    });

    test('the sample rotates both enums by seed', () {
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 0).status,
        ZfaIdempotencyStatus.values[0],
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 1).status,
        ZfaIdempotencyStatus.values[1],
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 0).replayPolicy,
        ZfaReplayPolicy.values[0],
      );
      expect(
        ZfaIdempotencyRecordMockData.single(seed: 1).replayPolicy,
        ZfaReplayPolicy.values[1],
      );
    });

    test('the list defaults to ten distinct seeds', () {
      expect(ZfaIdempotencyRecordMockData.list(), hasLength(10));
      expect(
        ZfaIdempotencyRecordMockData.list(
          count: 3,
        ).map((row) => row.leaseExpiresAtMillis),
        <int>[427, 428, 429],
      );
    });
  });
}
