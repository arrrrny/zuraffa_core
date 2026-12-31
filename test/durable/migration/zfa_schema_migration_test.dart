import 'package:test/test.dart';
import 'package:zuraffa_core/durable.dart';
import 'package:zuraffa_core/runtime.dart';

ZfaSchemaMigration _step(
  int from,
  int to,
  Map<String, Object?> Function(Map<String, Object?> record) migrate,
) => ZfaSchemaMigration(fromVersion: from, toVersion: to, migrate: migrate);

Map<String, Object?> Function(Map<String, Object?>) _addField(
  String name,
  Object? value,
) =>
    (record) => <String, Object?>{...record, name: value};

void main() {
  group('ZfaSchemaMigration', () {
    test('rejects a step that does not advance the version', () {
      expect(
        () => _step(2, 2, (record) => record),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _step(3, 2, (record) => record),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('keeps its version bounds', () {
      final step = _step(1, 2, _addField('owner', 'a'));
      expect(step.fromVersion, 1);
      expect(step.toVersion, 2);
    });
  });

  group('ZfaSchemaMigrationPlan', () {
    test('an empty plan is a no-op that stamps version 0', () {
      final plan = ZfaSchemaMigrationPlan(const <ZfaSchemaMigration>[]);
      expect(plan.isEmpty, isTrue);
      expect(plan.baseVersion, 0);
      expect(plan.latestVersion, 0);
      expect(plan.steps, isEmpty);
      expect(plan.stepFrom(0), isNull);

      final result = plan.migrate(<String, Object?>{'id': 'x'}, fromVersion: 0);
      expect(result.valueOrNull, <String, Object?>{
        'id': 'x',
        'schemaVersion': 0,
      });
    });

    test('orders steps by version regardless of input order', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(2, 3, _addField('c', 3)),
        _step(1, 2, _addField('b', 2)),
      ]);
      expect(plan.baseVersion, 1);
      expect(plan.latestVersion, 3);
      expect(plan.steps.map((step) => step.fromVersion), <int>[1, 2]);
      expect(plan.stepFrom(2)!.toVersion, 3);
    });

    test('rejects a gap in the chain', () {
      expect(
        () => ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
          _step(1, 2, (record) => record),
          _step(3, 4, (record) => record),
        ]),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('step 2 starts at 3 but step 1 ends at 2'),
          ),
        ),
      );
    });

    test('rejects two steps leaving the same version', () {
      expect(
        () => ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
          _step(1, 2, (record) => record),
          _step(1, 3, (record) => record),
        ]),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('runs every step in order and stamps the latest version', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, _addField('b', 2)),
        _step(2, 3, _addField('c', 3)),
      ]);
      final result = plan.migrate(<String, Object?>{'a': 1}, fromVersion: 1);
      expect(result.isOk, isTrue);
      expect(result.valueOrNull, <String, Object?>{
        'a': 1,
        'b': 2,
        'c': 3,
        'schemaVersion': 3,
      });
    });

    test('a record already at the latest version is returned stamped', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, _addField('b', 2)),
      ]);
      final result = plan.migrate(<String, Object?>{
        'a': 1,
        'schemaVersion': 2,
      }, fromVersion: 2);
      expect(result.valueOrNull, <String, Object?>{'a': 1, 'schemaVersion': 2});
    });

    test('refuses a record from a newer schema', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, _addField('b', 2)),
      ]);
      final result = plan.migrate(<String, Object?>{}, fromVersion: 5);
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<StorageFailure>());
      expect(result.errorOrNull!.code, 'schema_version_unsupported');
    });

    test('refuses a record older than the plan base', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(3, 4, _addField('d', 4)),
      ]);
      final result = plan.migrate(<String, Object?>{}, fromVersion: 1);
      expect(result.isErr, isTrue);
      expect(result.errorOrNull!.code, 'schema_migration_missing');
    });

    test('refuses a record that sits between step boundaries', () {
      // A step may span several versions (`1 -> 3` is legal), so a record
      // stamped v2 has no step starting at its version even though the chain
      // is contiguous between step endpoints.
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 3, _addField('c', 3)),
      ]);
      final result = plan.migrate(<String, Object?>{}, fromVersion: 2);
      expect(result.isErr, isTrue);
      expect(result.errorOrNull!.code, 'schema_migration_missing');
      expect(
        result.errorOrNull!.message,
        contains('No migration step from schemaVersion 2'),
      );
      expect(result.valueOrNull, isNull);
    });

    test('a spanning step still migrates a record from its own version', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 3, _addField('c', 3)),
      ]);
      final result = plan.migrate(<String, Object?>{'a': 1}, fromVersion: 1);
      expect(result.valueOrNull, <String, Object?>{
        'a': 1,
        'c': 3,
        'schemaVersion': 3,
      });
    });

    test('a throwing step fails typed and returns no partial record', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, _addField('b', 2)),
        _step(2, 3, (record) => throw StateError('bad payload ${record['b']}')),
      ]);
      final input = <String, Object?>{'a': 1};
      final result = plan.migrate(input, fromVersion: 1);
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<StorageFailure>());
      expect(result.errorOrNull!.code, 'schema_migration_failed');
      expect(result.errorOrNull!.message, contains('Migration 2 -> 3 failed'));
      expect(result.errorOrNull!.message, contains('bad payload 2'));
      expect(result.valueOrNull, isNull);
      // The caller's record is untouched: every step ran on a copy.
      expect(input, <String, Object?>{'a': 1});
    });

    test('a step mutating its input cannot corrupt the source record', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, (record) => record..['b'] = 2),
      ]);
      final input = <String, Object?>{'a': 1};
      final result = plan.migrate(input, fromVersion: 1);
      expect(result.valueOrNull, <String, Object?>{
        'a': 1,
        'b': 2,
        'schemaVersion': 2,
      });
      expect(input, <String, Object?>{'a': 1});
    });

    test('migrateAll is all or nothing', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(
          1,
          2,
          (record) => record['bad'] == true
              ? throw StateError('refused')
              : <String, Object?>{...record, 'b': 2},
        ),
      ]);

      final good = plan.migrateAll(<Map<String, Object?>>[
        <String, Object?>{'a': 1},
        <String, Object?>{'a': 2},
      ], fromVersion: 1);
      expect(good.valueOrNull, <Map<String, Object?>>[
        <String, Object?>{'a': 1, 'b': 2, 'schemaVersion': 2},
        <String, Object?>{'a': 2, 'b': 2, 'schemaVersion': 2},
      ]);

      final bad = plan.migrateAll(<Map<String, Object?>>[
        <String, Object?>{'a': 1},
        <String, Object?>{'a': 2, 'bad': true},
      ], fromVersion: 1);
      expect(bad.isErr, isTrue);
      expect(bad.valueOrNull, isNull);
      expect(bad.errorOrNull!.code, 'schema_migration_failed');
    });

    test(
      'a step mutating nested maps/lists leaves the caller record untouched',
      () {
        final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
          _step(1, 2, (record) {
            final meta = record['meta']! as Map<String, Object?>;
            // A migration copy rebuilds nested containers; the step mutates
            // that copy, never the caller's original nested structures.
            (meta['tags']! as List<Object?>).add('v2');
            meta['flag'] = true;
            return record;
          }),
        ]);
        final input = <String, Object?>{
          'id': 'x',
          'meta': <String, Object?>{
            'tags': <String>['v1'],
            'flag': false,
          },
        };
        final result = plan.migrate(input, fromVersion: 1);
        expect(result.isOk, isTrue);
        final migratedMeta =
            result.valueOrNull!['meta']! as Map<String, Object?>;
        expect(migratedMeta['tags'], contains('v2'));
        expect(migratedMeta['flag'], isTrue);
        // The caller's original nested structures are untouched.
        expect(input['meta'], <String, Object?>{
          'tags': <String>['v1'],
          'flag': false,
        });
      },
    );

    test('a step mutating a nested list then throwing leaves the caller record untouched', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, (record) {
          final meta = record['meta']! as Map<String, Object?>;
          (meta['tags']! as List<Object?>).add('v2');
          return record;
        }),
        _step(2, 3, (record) => throw StateError('boom')),
      ]);
      final input = <String, Object?>{
        'id': 'x',
        'meta': <String, Object?>{
          'tags': <String>['v1'],
          'flag': false,
        },
      };
      final result = plan.migrate(input, fromVersion: 1);
      expect(result.isErr, isTrue);
      expect(result.errorOrNull!.code, 'schema_migration_failed');
      expect(input['meta'], <String, Object?>{
        'tags': <String>['v1'],
        'flag': false,
      });
    });

    test('flat records and an empty plan behave exactly as before', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, (record) => <String, Object?>{...record, 'b': 2}),
      ]);
      final flat = <String, Object?>{'a': 1};
      expect(plan.migrate(flat, fromVersion: 1).valueOrNull, <String, Object?>{
        'a': 1,
        'b': 2,
        'schemaVersion': 2,
      });
      expect(flat, <String, Object?>{'a': 1});

      final empty = ZfaSchemaMigrationPlan(const <ZfaSchemaMigration>[]);
      expect(
        empty.migrate(<String, Object?>{'a': 1}, fromVersion: 0).valueOrNull,
        <String, Object?>{'a': 1, 'schemaVersion': 0},
      );
    });

    test('a nested non-String-keyed map is deep-copied too', () {
      final inner = <int, String>{1: 'one'};
      final input = <String, Object?>{'id': 'x', 'lookup': inner};
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, (record) {
          (record['lookup']! as Map<Object?, Object?>)[2] = 'two';
          return record;
        }),
      ]);
      final result = plan.migrate(input, fromVersion: 1);
      expect(result.isOk, isTrue);
      expect(
        (result.valueOrNull!['lookup']! as Map<Object?, Object?>)[2],
        'two',
      );
      expect(inner, <int, String>{1: 'one'});
    });

    test(
      'a step returning a cyclic structure fails typed instead of overflowing',
      () {
        final cyclic = <String, Object?>{'self': null};
        cyclic['self'] = cyclic;
        final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
          _step(1, 2, (record) => cyclic),
        ]);
        final result = plan.migrate(<String, Object?>{'a': 1}, fromVersion: 1);
        expect(result.isErr, isTrue);
        expect(result.errorOrNull!.code, 'schema_migration_failed');
      },
    );

    test(
      'a step returning a cyclic list fails typed instead of overflowing',
      () {
        // The LIST cycle branch of _deepCopyValue (line 71): a step hands back a
        // map holding a list that contains itself, so re-copying it must reject
        // the cycle on the list path, not only the map path.
        final cyclicList = <Object?>[null];
        cyclicList.add(cyclicList);
        final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
          _step(1, 2, (record) => <String, Object?>{...record, 'loop': cyclicList}),
        ]);
        final result = plan.migrate(<String, Object?>{'a': 1}, fromVersion: 1);
        expect(result.isErr, isTrue);
        expect(result.errorOrNull!.code, 'schema_migration_failed');
      },
    );

    test('a structure nested deeper than the guard fails typed instead of overflowing', () {
      Object? nested = <Object?>['leaf'];
      for (var i = 0; i < 70; i++) {
        nested = <Object?>[nested];
      }
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, (record) => <String, Object?>{...record, 'deep': nested}),
      ]);
      final result = plan.migrate(<String, Object?>{'a': 1}, fromVersion: 1);
      expect(result.isErr, isTrue);
      expect(result.errorOrNull!.code, 'schema_migration_failed');
    });

    test('migrateAll rejects a negative fromVersion up front, even with no records', () {
      final plan = ZfaSchemaMigrationPlan(<ZfaSchemaMigration>[
        _step(1, 2, _addField('b', 2)),
      ]);
      // An empty batch must not skip the validation: a negative fromVersion
      // is rejected before any record is looked at. The reported bug: an
      // empty migrateAll with a negative version answered Ok([]).
      final empty = plan.migrateAll(
        const <Map<String, Object?>>[],
        fromVersion: -1,
      );
      expect(empty.isErr, isTrue);
      expect(empty.valueOrNull, isNull);
      expect(empty.errorOrNull, isA<StorageFailure>());
      expect(empty.errorOrNull!.code, 'schema_version_negative');
      expect(empty.errorOrNull!.message, contains('non-negative'));

      final withRecords = plan.migrateAll(<Map<String, Object?>>[
        <String, Object?>{'a': 1},
      ], fromVersion: -1);
      expect(withRecords.isErr, isTrue);
      expect(withRecords.valueOrNull, isNull);
      expect(withRecords.errorOrNull!.code, 'schema_version_negative');
    });
  });
}
