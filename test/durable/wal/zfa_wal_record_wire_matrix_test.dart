import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
// The generated field/seed companions are deliberately outside `durable.dart`'s
// `show` allowlist (AGENTS.md rule 2 — the public surface is pinned), so the
// kill set reaches them through the library they are generated into, exactly as
// the release gates reach their subjects.
import 'package:zuraffa_core/src/durable/wal/zfa_wal_journal.dart'
    show ZfaWalRecordFields, ZfaWalRecordMockData;

// ZFC-017 ledger row — the kill set that lets `zfa_wal_journal.zorphy.dart`
// enter `mutation-scope.xml` (zuraffa_core#114).
//
// The generated wire surface of `ZfaWalRecord` had 100% LINE coverage and 69
// surviving mutants: the JSON-Pointer literals (`'/sequence'` -> `'*sequence'`,
// `builtin.arith.div`) on the decode paths, the lens paths, the field pointers
// and the `resolvePath` switch keys; the `maxDepth = 64` defaults and the
// `max_depth_exceeded` message; the schemaVersion ladder; the strict-mode
// `unknown_field` rejection; the `_boundaryDescribe` clipping; the
// `Object.hashAll` field order; the mock-seeder constants; and the
// `violations.add(...)` deletions (`builtin.function.removeVoidCall*`).
//
// Every expectation below is a value a WAL consumer can depend on, so the row
// kills the mutants rather than excluding them.
void main() {
  ZfaWalRecord record({
    int sequence = 1,
    String intentName = 'intent',
    String intentDigest = 'digest',
    Map<String, Object?> wirePayload = const <String, Object?>{'k': 'v'},
    bool replaySafe = true,
    ZfaWalStatus status = ZfaWalStatus.pending,
  }) => ZfaWalRecord.fromTrusted(
    sequence: sequence,
    intentName: intentName,
    intentDigest: intentDigest,
    wirePayload: wirePayload,
    replaySafe: replaySafe,
    status: status,
  );

  Map<String, Object?> wire() => record().toWire();

  /// The single violation of a boundary error, failing when the result is not an
  /// error or carries a different number of violations.
  FieldViolation singleViolation(ZorphyBoundaryResult<ZfaWalRecord> result) {
    final err = result as BoundaryErr<ZfaWalRecord>;
    expect(err.violations, hasLength(1));
    return err.violations.single;
  }

  /// The decodable field names, in declaration order, with a value of a kind
  /// each field's own boundary check must reject.
  const wrongKinds = <String, Object?>{
    'sequence': 'seven',
    'intentName': 7,
    'intentDigest': 7,
    'wirePayload': 'nope',
    'replaySafe': 'yes',
    'status': 7,
  };

  group('schemaVersion ladder', () {
    test('a non-int schemaVersion is a violation at the version pointer', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': '1',
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
      expect(v.actual, 'String ("1")');
      expect(v.code, isNull);
    });

    test('a schemaVersion above the ceiling names the accepted range', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{...wire(), 'schemaVersion': 2}),
      );
      expect(v.path, '/schemaVersion');
      // The ceiling is a contract, not an implementation detail: a reader can
      // match on this text to tell "too new" from "wrong type".
      expect(v.expected, 'int <= 1');
      expect(v.actual, 'int ("2")');
    });

    test('a schemaVersion at the ceiling decodes and is stripped', () {
      final result = ZfaWalRecord.fromWire(<String, Object?>{
        ...wire(),
        'schemaVersion': 1,
      }, mode: ZorphyWireMode.strict);
      // Strict mode proves the key was REMOVED before the unknown-key pass: a
      // leftover `schemaVersion` would be reported here.
      expect(
        result.fold<Object?>((value) => value, (failure) => failure),
        record(),
      );
    });

    test('a schemaVersion below 1 is tolerated as a legacy record', () {
      final result = ZfaWalRecord.fromWire(<String, Object?>{
        ...wire(),
        'schemaVersion': 0,
      }, mode: ZorphyWireMode.strict);
      expect(result.isOk, isTrue);
    });

    test('an absent schemaVersion defaults to the current version', () {
      expect(ZfaWalRecord.fromWire(wire()).isOk, isTrue);
    });
  });

  group('decode depth guard', () {
    test('a depth past the ceiling fails closed at the root pointer', () {
      final v = singleViolation(ZfaWalRecord.fromWire(wire(), depth: 65));
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('a depth exactly at the ceiling still decodes', () {
      expect(ZfaWalRecord.fromWire(wire(), depth: 64).isOk, isTrue);
    });

    test('a caller-supplied maxDepth is the ceiling that is reported', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(wire(), depth: 3, maxDepth: 2),
      );
      expect(v.expected, 'depth <= 2');
      expect(v.actual, 'depth 3');
    });
  });

  group('strict wire mode', () {
    test('an undeclared key is reported at its own pointer', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{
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
      final result = ZfaWalRecord.fromWire(wire(), mode: ZorphyWireMode.strict);
      expect(result.isOk, isTrue);
    });

    test('tolerant mode drops an undeclared key without complaining', () {
      final result = ZfaWalRecord.fromWire(<String, Object?>{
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
          ZfaWalRecord.fromWire(<String, Object?>{
            ...wire(),
            entry.key: entry.value,
          }),
        );
        expect(v.path, '/${entry.key}');
      });
    }

    test('a mistyped field reports its runtime type and value text', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{
          ...wire(),
          'sequence': 'seven',
        }),
      );
      expect(v.expected, 'int');
      expect(v.actual, 'String ("seven")');
    });

    test('a long value is clipped to sixty characters plus an ellipsis', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{
          ...wire(),
          'sequence': 'x' * 65,
        }),
      );
      expect(v.actual, 'String ("${'x' * 60}\u{2026}")');
      expect(v.actual, endsWith('\u{2026}")'));
    });

    test('a mistyped status names the accepted enum values', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{...wire(), 'status': 'nope'}),
      );
      expect(v.path, '/status');
      expect(v.expected, 'one of: pending, committed');
      expect(v.actual, 'String ("nope")');
    });

    test('a null element inside wirePayload survives the decode', () {
      final result = ZfaWalRecord.fromWire(<String, Object?>{
        ...wire(),
        'wirePayload': <String, Object?>{'n': null, 'k': 'v'},
      });
      final decoded = result.fold<ZfaWalRecord?>((v) => v, (_) => null);
      expect(decoded!.wirePayload, <String, Object?>{'n': null, 'k': 'v'});
    });

    test('a non-map wirePayload is a violation at its pointer', () {
      final v = singleViolation(
        ZfaWalRecord.fromWire(<String, Object?>{
          ...wire(),
          'wirePayload': null,
        }),
      );
      expect(v.path, '/wirePayload');
      expect(v.expected, 'Map<String, Object?>');
      expect(v.actual, 'null');
    });
  });

  group('toWire', () {
    test('every field is encoded and the enum goes out by name', () {
      expect(wire(), <String, Object?>{
        'sequence': 1,
        'intentName': 'intent',
        'intentDigest': 'digest',
        'wirePayload': <String, Object?>{'k': 'v'},
        'replaySafe': true,
        'status': 'pending',
      });
    });

    test('a depth past the ceiling throws the guarded message', () {
      expect(
        () => record().toWire(depth: 65),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
                'ZfaWalRecord',
          ),
        ),
      );
    });

    test('the default ceiling is 64', () {
      expect(record().toWire(depth: 64), containsPair('sequence', 1));
      expect(() => record().toWire(depth: 64), returnsNormally);
    });

    test('toJson is the wire form', () {
      expect(record().toJson(), wire());
      expect(
        ZfaWalRecord.fromJson(
          record().toJson(),
        ).fold<Object?>((value) => value, (failure) => failure),
        record(),
      );
    });
  });

  group('resolvePath', () {
    for (final field in wrongKinds.keys) {
      test('a /\$field pointer resolves to a lens that names it', () {
        final lens = ZfaWalRecord.resolvePath('/$field');
        expect(lens, isNotNull);
        expect(lens!.path, '/$field');
      });
    }

    test('an undeclared pointer resolves to null', () {
      expect(ZfaWalRecord.resolvePath('/nope'), isNull);
      expect(ZfaWalRecord.resolvePath(''), isNull);
    });

    test('a resolved lens reads and writes through copyWith', () {
      final lens = ZfaWalRecord.resolvePath('/intentName')!;
      expect(lens.get(record()), 'intent');
      expect(lens.set(record(), 'other'), record(intentName: 'other'));
    });
  });

  group('lenses', () {
    test('one lens per writable field, each naming its pointer', () {
      expect(
        <String>[
          ZfaWalRecord.lenses.sequence.path,
          ZfaWalRecord.lenses.intentName.path,
          ZfaWalRecord.lenses.intentDigest.path,
          ZfaWalRecord.lenses.wirePayload.path,
          ZfaWalRecord.lenses.replaySafe.path,
          ZfaWalRecord.lenses.status.path,
        ],
        <String>[
          '/sequence',
          '/intentName',
          '/intentDigest',
          '/wirePayload',
          '/replaySafe',
          '/status',
        ],
      );
    });

    test('a typed lens reads and writes only its own field', () {
      expect(ZfaWalRecord.lenses.sequence.get(record()), 1);
      expect(
        ZfaWalRecord.lenses.sequence.set(record(), 9),
        record(sequence: 9),
      );
      expect(
        ZfaWalRecord.lenses.status.set(record(), ZfaWalStatus.committed),
        record(status: ZfaWalStatus.committed),
      );
      expect(
        ZfaWalRecord.lenses.wirePayload.set(record(), const <String, Object?>{
          'other': 2,
        }),
        record(wirePayload: const <String, Object?>{'other': 2}),
      );
    });
  });

  group('fields', () {
    test('one descriptor per field, each naming its pointer and wire key', () {
      expect(
        <String>[
          ZfaWalRecordFields.sequence.pointer,
          ZfaWalRecordFields.intentName.pointer,
          ZfaWalRecordFields.intentDigest.pointer,
          ZfaWalRecordFields.wirePayload.pointer,
          ZfaWalRecordFields.replaySafe.pointer,
          ZfaWalRecordFields.status.pointer,
        ],
        <String>[
          '/sequence',
          '/intentName',
          '/intentDigest',
          '/wirePayload',
          '/replaySafe',
          '/status',
        ],
      );
      expect(ZfaWalRecordFields.all.map((field) => field.pointer), <String>[
        '/sequence',
        '/intentName',
        '/intentDigest',
        '/wirePayload',
        '/replaySafe',
        '/status',
      ]);
      expect(ZfaWalRecordFields.all.map((field) => field.name), <String>[
        'sequence',
        'intentName',
        'intentDigest',
        'wirePayload',
        'replaySafe',
        'status',
      ]);
      expect(ZfaWalRecordFields.all.map((field) => field.jsonKey), <String>[
        'sequence',
        'intentName',
        'intentDigest',
        'wirePayload',
        'replaySafe',
        'status',
      ]);
    });

    test('a descriptor reads and writes its own field', () {
      expect(ZfaWalRecordFields.intentDigest.get(record()), 'digest');
      expect(
        ZfaWalRecordFields.intentDigest.set(record(), 'other'),
        record(intentDigest: 'other'),
      );
      expect(
        ZfaWalRecordFields.replaySafe.set(record(), false),
        record(replaySafe: false),
      );
      expect(
        ZfaWalRecordFields.sequence.asObject.set(record(), 4),
        record(sequence: 4),
      );
    });
  });

  group('mock seeder', () {
    test('the seed rotates the sequence past the 337 offset', () {
      expect(ZfaWalRecordMockData.single(seed: 0).sequence, 337);
      expect(ZfaWalRecordMockData.single(seed: 5).sequence, 342);
    });

    test('the seed labels both dashed string fields', () {
      final seeded = ZfaWalRecordMockData.single(seed: 5);
      expect(seeded.intentName, 'intentname-5');
      expect(seeded.intentDigest, 'intentdigest-5');
    });

    test('the sample rotates replaySafe and the status enum by seed', () {
      expect(ZfaWalRecordMockData.single(seed: 0).replaySafe, isTrue);
      expect(ZfaWalRecordMockData.single(seed: 1).replaySafe, isFalse);
      expect(
        ZfaWalRecordMockData.single(seed: 0).status,
        ZfaWalStatus.values[0],
      );
      expect(
        ZfaWalRecordMockData.single(seed: 1).status,
        ZfaWalStatus.values[1],
      );
    });

    test('the list defaults to ten distinct seeds', () {
      expect(ZfaWalRecordMockData.list(), hasLength(10));
      expect(
        ZfaWalRecordMockData.list(count: 3).map((row) => row.sequence),
        <int>[337, 338, 339],
      );
    });
  });

  // `Object.hashAll` combines its arguments in order, so the generated field
  // order is only observable against an explicitly built combination: an
  // equality assertion moves both sides together and cannot see a reordering.
  group('hashCode field order', () {
    test('the hash combines the fields in declaration order', () {
      final value = record();
      expect(
        value.hashCode,
        Object.hashAll(<Object?>[
          value.sequence,
          value.intentName,
          value.intentDigest,
          ZorphyCollections.hash(value.wirePayload),
          value.replaySafe,
          value.status,
        ]),
      );
    });
  });
}
