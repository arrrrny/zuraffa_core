import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/src/durable/sync/zfa_sync_outbox.dart';

/// ZFC-017 ledger row — the kill set that lets the generated
/// `zfa_sync_outbox.zorphy.dart` hold 100% mutation coverage.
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

  Map<String, Object?> validWire() => <String, Object?>{
    'entryId': 'entry-1',
    'entityType': 'Product',
    'entityKeyWire': <String, Object?>{'id': 'p1'},
    'requestId': 'req-1',
    'patchWire': <String, Object?>{'op': 'merge'},
    'createdAtMillis': 1000,
  };

  ZfaOutboxEntry trusted() => ZfaOutboxEntry.fromTrusted(
    entryId: 'entry-1',
    entityType: 'Product',
    entityKeyWire: <String, Object?>{'id': 'p1'},
    requestId: 'req-1',
    patchWire: <String, Object?>{'op': 'merge'},
    createdAtMillis: 1000,
  );

  group('schemaVersion envelope', () {
    test('absent schemaVersion => 1, decodes', () {
      expect(ZfaOutboxEntry.fromWire(validWire()).isOk, isTrue);
    });

    test('non-int schemaVersion reports /schemaVersion', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'schemaVersion': '1',
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
    });

    test('schemaVersion > current reports int <= 1', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'schemaVersion': 2,
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
    });

    test('schemaVersion < 1 is a no-op and decodes', () {
      expect(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'schemaVersion': 0,
        }).isOk,
        isTrue,
      );
    });

    test('strict strips schemaVersion: 1, not unknown', () {
      expect(
        ZfaOutboxEntry.fromWire(<String, Object?>{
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
        ZfaOutboxEntry.fromWire(validWire(), depth: 65, maxDepth: 64),
      );
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('depth == maxDepth still decodes, default is 64', () {
      expect(ZfaOutboxEntry.fromWire(validWire(), depth: 64).isOk, isTrue);
      expect(ZfaOutboxEntry.fromWire(validWire(), depth: 65).isOk, isFalse);
      expect(
        ZfaOutboxEntry.fromWire(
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
              'ZfaOutboxEntry',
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
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'surprise': 1,
        }).isOk,
        isTrue,
      );
    });

    test('strict mode reports the escaped pointer', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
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
        ZfaOutboxEntry.fromWire(validWire(), mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });
  });

  group('field coercion violations', () {
    test('a non-string entryId reports /entryId', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'entryId': 7,
        }),
      );
      expect(v.path, '/entryId');
      expect(v.expected, 'String');
      expect(v.actual, 'int ("7")');
    });

    test('a missing entityType reports the type as null', () {
      final wire = validWire()..remove('entityType');
      final v = singleViolation(ZfaOutboxEntry.fromWire(wire));
      expect(v.path, '/entityType');
      expect(v.actual, 'null');
    });

    test('a non-map entityKeyWire reports /entityKeyWire', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'entityKeyWire': 5,
        }),
      );
      expect(v.path, '/entityKeyWire');
      expect(v.expected, 'Map<String, Object?>');
    });

    test('a non-string requestId reports /requestId', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'requestId': 9,
        }),
      );
      expect(v.path, '/requestId');
    });

    test('a non-map patchWire reports /patchWire', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'patchWire': 'nope',
        }),
      );
      expect(v.path, '/patchWire');
      expect(v.expected, 'Map<String, Object?>');
    });

    test('a non-int createdAtMillis reports /createdAtMillis', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'createdAtMillis': 'later',
        }),
      );
      expect(v.path, '/createdAtMillis');
      expect(v.expected, 'int');
    });
  });

  group('violation text is clipped at 60 characters', () {
    test('an over-long actual value is clipped with an ellipsis', () {
      final v = singleViolation(
        ZfaOutboxEntry.fromWire(<String, Object?>{
          ...validWire(),
          'createdAtMillis': 'y' * 65,
        }),
      );
      expect(v.path, '/createdAtMillis');
      expect(v.actual, endsWith('\u{2026}")'));
      expect(v.actual, contains('y' * 60));
    });
  });

  group('map decoding keeps explicit nulls', () {
    test('a null entry inside patchWire is preserved', () {
      final result = ZfaOutboxEntry.fromWire(<String, Object?>{
        ...validWire(),
        'patchWire': <String, Object?>{'a': null, 'b': 1},
      });
      expect(result.isOk, isTrue);
      expect(result.valueOrNull!.patchWire, <String, Object?>{
        'a': null,
        'b': 1,
      });
    });
  });

  group('toWire shapes', () {
    test('toWire writes every field', () {
      expect(trusted().toWire(), validWire());
    });

    test('fromJson / toJson round-trip through the wire', () {
      final value = trusted();
      final back = ZfaOutboxEntry.fromJson(value.toJson());
      expect(back.valueOrNull, value);
    });
  });

  group('pointer resolution', () {
    test('every declared pointer resolves, unknown ones do not', () {
      for (final pointer in <String>[
        '/entryId',
        '/entityType',
        '/entityKeyWire',
        '/requestId',
        '/patchWire',
        '/createdAtMillis',
      ]) {
        final lens = ZfaOutboxEntry.resolvePath(pointer);
        expect(lens, isNotNull, reason: pointer);
        expect(lens!.path, pointer);
      }
      expect(ZfaOutboxEntry.resolvePath('/bogus'), isNull);
      expect(ZfaOutboxEntry.resolvePath('entryId'), isNull);
      expect(ZfaOutboxEntry.resolvePath(''), isNull);
    });

    test('the createdAtMillis lens reads and writes', () {
      final lens = ZfaOutboxEntry.resolvePath('/createdAtMillis')!;
      final entry = trusted();
      expect(lens.get(entry), 1000);
      expect(lens.set(entry, 2000).createdAtMillis, 2000);
    });
  });

  group('typed lenses and field descriptors', () {
    test('each lens carries its own JSON-Pointer path and round-trips', () {
      final entry = trusted();
      expect(ZfaOutboxEntry.lenses.entryId.path, '/entryId');
      expect(ZfaOutboxEntry.lenses.entityType.path, '/entityType');
      expect(ZfaOutboxEntry.lenses.entityKeyWire.path, '/entityKeyWire');
      expect(ZfaOutboxEntry.lenses.requestId.path, '/requestId');
      expect(ZfaOutboxEntry.lenses.patchWire.path, '/patchWire');
      expect(ZfaOutboxEntry.lenses.createdAtMillis.path, '/createdAtMillis');
      expect(ZfaOutboxEntry.lenses.entryId.get(entry), 'entry-1');
      expect(
        ZfaOutboxEntry.lenses.entityType.set(entry, 'Order').entityType,
        'Order',
      );
      expect(
        ZfaOutboxEntry.lenses.createdAtMillis.set(entry, 5).createdAtMillis,
        5,
      );
    });

    test('field descriptors name, key and point at the same field', () {
      expect(ZfaOutboxEntryFields.entryId.name, 'entryId');
      expect(ZfaOutboxEntryFields.entryId.jsonKey, 'entryId');
      expect(ZfaOutboxEntryFields.entryId.pointer, '/entryId');
      expect(ZfaOutboxEntryFields.patchWire.pointer, '/patchWire');
      expect(ZfaOutboxEntryFields.createdAtMillis.jsonKey, 'createdAtMillis');
      expect(ZfaOutboxEntryFields.all, hasLength(6));
      expect(ZfaOutboxEntryFields.all.map((f) => f.pointer).toList(), <String>[
        '/entryId',
        '/entityType',
        '/entityKeyWire',
        '/requestId',
        '/patchWire',
        '/createdAtMillis',
      ]);
    });
  });

  group('copyWith', () {
    test('every field is replaceable', () {
      final entry = trusted();
      expect(entry.copyWith(entryId: 'entry-9').entryId, 'entry-9');
      expect(entry.copyWith(entityType: 'Order').entityType, 'Order');
      expect(
        entry
            .copyWith(entityKeyWire: <String, Object?>{'id': 'p9'})
            .entityKeyWire,
        <String, Object?>{'id': 'p9'},
      );
      expect(entry.copyWith(requestId: 'req-9').requestId, 'req-9');
      expect(
        entry.copyWith(patchWire: <String, Object?>{'op': 'replace'}).patchWire,
        <String, Object?>{'op': 'replace'},
      );
      expect(entry.copyWith(createdAtMillis: 9).createdAtMillis, 9);
      expect(entry.copyWith().entryId, 'entry-1');
    });
  });

  group('mock seeder constants', () {
    test('createdAtMillis seeds offset from 537', () {
      expect(ZfaOutboxEntryMockData.single(seed: 0).createdAtMillis, 537);
      expect(ZfaOutboxEntryMockData.single(seed: 4).createdAtMillis, 541);
    });

    test('ids seed from the index', () {
      expect(ZfaOutboxEntryMockData.single(seed: 2).entryId, 'entryid-2');
      expect(ZfaOutboxEntryMockData.single(seed: 2).entityType, 'entitytype-2');
      expect(ZfaOutboxEntryMockData.single(seed: 2).requestId, 'requestid-2');
    });

    test('list defaults to ten entries and honours a count', () {
      expect(ZfaOutboxEntryMockData.list(), hasLength(10));
      expect(ZfaOutboxEntryMockData.list(count: 3), hasLength(3));
      expect(ZfaOutboxEntryMockData.list(count: 0), isEmpty);
    });

    test('every mock value round-trips through the wire', () {
      for (final entry in ZfaOutboxEntryMockData.list(count: 12)) {
        final back = ZfaOutboxEntry.fromWire(entry.toWire());
        expect(back.valueOrNull, entry);
      }
    });
  });
}
