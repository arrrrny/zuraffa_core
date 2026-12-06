import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
// The generated field/seed companions are deliberately outside `durable.dart`'s
// `show` allowlist (AGENTS.md rule 2 — the public surface is pinned), so the
// kill set reaches them through the library they are generated into, exactly as
// the release gates reach their subjects.
import 'package:zuraffa_core/src/durable/sync/zfa_sync_outbox.dart'
    show ZfaOutboxEntryFields, ZfaOutboxEntryMockData;

// ZFC-017 ledger row — the kill set that lets `zfa_sync_outbox.zorphy.dart`
// enter `mutation-scope.xml` (zuraffa_core#114).
//
// The generated wire surface of `ZfaOutboxEntry` had 100% LINE coverage and 78
// surviving mutants: the JSON-Pointer literals (`'/entryId'` -> `'*entryId'`,
// `builtin.arith.div`) on the decode paths, lens paths, field pointers and
// `resolvePath` switch keys; the `maxDepth = 64` defaults and the
// `max_depth_exceeded` message; the schemaVersion ladder; the strict-mode
// `unknown_field` rejection; the `==` chain and its `hashAll` order; the
// `copyWith` null sentinel; the map-element null branch; the
// `_boundaryDescribe` clipping; the mock-seeder constants; and the
// `violations.add(...)` deletions (`builtin.function.removeVoidCall*`).
//
// Every expectation below is a value an outbox consumer can depend on, so the
// row kills the mutants rather than excluding them.
void main() {
  ZfaOutboxEntry record({
    String entryId = 'entry',
    String entityType = 'Order',
    Map<String, Object?> entityKeyWire = const <String, Object?>{'id': 'o1'},
    String requestId = 'request',
    Map<String, Object?> patchWire = const <String, Object?>{'total': 7},
    int createdAtMillis = 1000,
  }) => ZfaOutboxEntry.fromTrusted(
    entryId: entryId,
    entityType: entityType,
    entityKeyWire: entityKeyWire,
    requestId: requestId,
    patchWire: patchWire,
    createdAtMillis: createdAtMillis,
  );

  Map<String, Object?> wire() => record().toWire();

  /// The single violation of a boundary error, failing when the result is not an
  /// error or carries a different number of violations.
  FieldViolation singleViolation(ZorphyBoundaryResult<ZfaOutboxEntry> result) {
    final err = result as BoundaryErr<ZfaOutboxEntry>;
    expect(err.violations, hasLength(1));
    return err.violations.single;
  }

  /// The decodable field names, in declaration order, with a value of a kind
  /// each field's own boundary check must reject.
  const wrongKinds = <String, Object?>{
    'entryId': 7,
    'entityType': 7,
    'entityKeyWire': 'nope',
    'requestId': 7,
    'patchWire': 'nope',
    'createdAtMillis': 'soon',
  };

  group('schemaVersion ladder', () {
    test('a non-int schemaVersion is a violation at the version pointer', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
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
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': 2,
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
      expect(v.actual, 'int ("2")');
    });

    test('a schemaVersion at the ceiling decodes and is stripped', () {
      final result = ZfaOutboxEntry.fromWire(<String, Object?>{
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
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...wire(),
          'schemaVersion': 0,
        }).isOk,
        isTrue,
      );
    });
  });

  group('decode depth guard', () {
    test('a depth past the ceiling fails closed at the root pointer', () {
      final v = singleViolation(ZfaOutboxEntry.fromWire(wire(), depth: 65));
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('a depth exactly at the ceiling still decodes', () {
      expect(ZfaOutboxEntry.fromWire(wire(), depth: 64).isOk, isTrue);
    });

    test('a caller-supplied maxDepth is the ceiling that is reported', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(wire(), depth: 3, maxDepth: 2),
      );
      expect(v.expected, 'depth <= 2');
      expect(v.actual, 'depth 3');
    });
  });

  group('strict wire mode', () {
    test('an undeclared key is reported at its own pointer', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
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
        ZfaOutboxEntry.fromWire(wire(), mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('tolerant mode drops an undeclared key without complaining', () {
      final result = ZfaOutboxEntry.fromWire(<String, Object?>{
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
          ZfaOutboxEntry.fromWire(<String, Object?>{
            ...wire(),
            entry.key: entry.value,
          }),
        );
        expect(v.path, '/${entry.key}');
      });
    }

    test('a mistyped field reports its runtime type and value text', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...wire(),
          'createdAtMillis': 'soon',
        }),
      );
      expect(v.expected, 'int');
      expect(v.actual, 'String ("soon")');
    });

    test('a long value is clipped to sixty characters plus an ellipsis', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...wire(),
          'createdAtMillis': 'x' * 65,
        }),
      );
      expect(v.actual, 'String ("${'x' * 60}\u{2026}")');
    });

    test('a null element inside a map field survives the decode', () {
      final result = ZfaOutboxEntry.fromWire(<String, Object?>{
        ...wire(),
        'entityKeyWire': <String, Object?>{'n': null, 'id': 'o1'},
        'patchWire': <String, Object?>{'n': null, 'total': 7},
      });
      final decoded = result.fold<ZfaOutboxEntry?>((v) => v, (_) => null);
      expect(decoded!.entityKeyWire, <String, Object?>{'n': null, 'id': 'o1'});
      expect(decoded.patchWire, <String, Object?>{'n': null, 'total': 7});
    });

    test('a non-map field value is a violation at its pointer', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...wire(),
          'patchWire': null,
        }),
      );
      expect(v.path, '/patchWire');
      expect(v.expected, 'Map<String, Object?>');
      expect(v.actual, 'null');
    });
  });

  group('toWire', () {
    test('every field is encoded', () {
      expect(wire(), <String, Object?>{
        'entryId': 'entry',
        'entityType': 'Order',
        'entityKeyWire': <String, Object?>{'id': 'o1'},
        'requestId': 'request',
        'patchWire': <String, Object?>{'total': 7},
        'createdAtMillis': 1000,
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
                'ZfaOutboxEntry',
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
        ZfaOutboxEntry.fromJson(
          record().toJson(),
        ).fold<Object?>((value) => value, (failure) => failure),
        record(),
      );
    });
  });

  group('equality', () {
    test('equality compares every field', () {
      final base = record();
      expect(base, record());
      expect(base, isNot(record(entryId: 'other')));
      expect(base, isNot(record(entityType: 'other')));
      expect(
        base,
        isNot(record(entityKeyWire: const <String, Object?>{'x': 1})),
      );
      expect(base, isNot(record(requestId: 'other')));
      expect(base, isNot(record(patchWire: const <String, Object?>{'x': 1})));
      expect(base, isNot(record(createdAtMillis: 1001)));
      expect(base, isNot(Object()));
    });

    // `Object.hashAll` combines its arguments in order, so the generated field
    // order is only observable against an explicitly built combination.
    test('the hash combines the fields in declaration order', () {
      final value = record();
      expect(
        value.hashCode,
        Object.hashAll(<Object?>[
          value.entryId,
          value.entityType,
          ZorphyCollections.hash(value.entityKeyWire),
          value.requestId,
          ZorphyCollections.hash(value.patchWire),
          value.createdAtMillis,
        ]),
      );
    });
  });

  group('copyWith', () {
    test('an empty copyWith keeps every field', () {
      expect(record().copyWith(), record());
    });

    test('each field is replaceable on its own', () {
      expect(record().copyWith(entryId: 'e2').entryId, 'e2');
      expect(record().copyWith(entityType: 'Other').entityType, 'Other');
      expect(
        record()
            .copyWith(entityKeyWire: const <String, Object?>{'id': 'o2'})
            .entityKeyWire,
        <String, Object?>{'id': 'o2'},
      );
      expect(record().copyWith(requestId: 'r2').requestId, 'r2');
      expect(
        record()
            .copyWith(patchWire: const <String, Object?>{'total': 8})
            .patchWire,
        <String, Object?>{'total': 8},
      );
      expect(record().copyWith(createdAtMillis: 2).createdAtMillis, 2);
      // Only the named field moves: everything else is carried over.
      expect(record().copyWith(createdAtMillis: 2), record(createdAtMillis: 2));
    });
  });

  group('resolvePath', () {
    for (final field in wrongKinds.keys) {
      test('a /\$field pointer resolves to a lens that names it', () {
        final lens = ZfaOutboxEntry.resolvePath('/$field');
        expect(lens, isNotNull);
        expect(lens!.path, '/$field');
      });
    }

    test('an undeclared pointer resolves to null', () {
      expect(ZfaOutboxEntry.resolvePath('/nope'), isNull);
    });

    test('a resolved lens reads and writes through copyWith', () {
      final lens = ZfaOutboxEntry.resolvePath('/entityType')!;
      expect(lens.get(record()), 'Order');
      expect(lens.set(record(), 'Other'), record(entityType: 'Other'));
    });
  });

  group('lenses', () {
    test('one lens per writable field, each naming its pointer', () {
      expect(
        <String>[
          ZfaOutboxEntry.lenses.entryId.path,
          ZfaOutboxEntry.lenses.entityType.path,
          ZfaOutboxEntry.lenses.entityKeyWire.path,
          ZfaOutboxEntry.lenses.requestId.path,
          ZfaOutboxEntry.lenses.patchWire.path,
          ZfaOutboxEntry.lenses.createdAtMillis.path,
        ],
        <String>[
          '/entryId',
          '/entityType',
          '/entityKeyWire',
          '/requestId',
          '/patchWire',
          '/createdAtMillis',
        ],
      );
    });

    test('a typed lens reads and writes only its own field', () {
      expect(ZfaOutboxEntry.lenses.entryId.get(record()), 'entry');
      expect(
        ZfaOutboxEntry.lenses.entryId.set(record(), 'e2'),
        record(entryId: 'e2'),
      );
      expect(
        ZfaOutboxEntry.lenses.patchWire.set(record(), const <String, Object?>{
          'total': 9,
        }),
        record(patchWire: const <String, Object?>{'total': 9}),
      );
    });
  });

  group('fields', () {
    test('one descriptor per field, each naming its pointer and wire key', () {
      const pointers = <String>[
        '/entryId',
        '/entityType',
        '/entityKeyWire',
        '/requestId',
        '/patchWire',
        '/createdAtMillis',
      ];
      const names = <String>[
        'entryId',
        'entityType',
        'entityKeyWire',
        'requestId',
        'patchWire',
        'createdAtMillis',
      ];
      expect(<String>[
        ZfaOutboxEntryFields.entryId.pointer,
        ZfaOutboxEntryFields.entityType.pointer,
        ZfaOutboxEntryFields.entityKeyWire.pointer,
        ZfaOutboxEntryFields.requestId.pointer,
        ZfaOutboxEntryFields.patchWire.pointer,
        ZfaOutboxEntryFields.createdAtMillis.pointer,
      ], pointers);
      expect(ZfaOutboxEntryFields.all.map((field) => field.pointer), pointers);
      expect(ZfaOutboxEntryFields.all.map((field) => field.name), names);
      expect(ZfaOutboxEntryFields.all.map((field) => field.jsonKey), names);
    });

    test('a descriptor reads and writes its own field', () {
      expect(ZfaOutboxEntryFields.createdAtMillis.get(record()), 1000);
      expect(
        ZfaOutboxEntryFields.createdAtMillis.set(record(), 5),
        record(createdAtMillis: 5),
      );
      expect(
        ZfaOutboxEntryFields.entityType.asObject.set(record(), 'Other'),
        record(entityType: 'Other'),
      );
    });
  });

  group('mock seeder', () {
    test('the seed rotates the timestamp past its 537 offset', () {
      expect(ZfaOutboxEntryMockData.single(seed: 0).createdAtMillis, 537);
      expect(ZfaOutboxEntryMockData.single(seed: 5).createdAtMillis, 542);
    });

    test('the seed labels every dashed string field', () {
      final seeded = ZfaOutboxEntryMockData.single(seed: 5);
      expect(seeded.entryId, 'entryid-5');
      expect(seeded.entityType, 'entitytype-5');
      expect(seeded.requestId, 'requestid-5');
    });

    test('the list defaults to ten distinct seeds', () {
      expect(ZfaOutboxEntryMockData.list(), hasLength(10));
      expect(
        ZfaOutboxEntryMockData.list(count: 3).map((row) => row.createdAtMillis),
        <int>[537, 538, 539],
      );
    });
  });
}
