import 'package:test/test.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// ZFC-017 ledger row 6 — the kill set that lets `zfa_layer_spec.zorphy.dart`
/// enter `mutation-scope.xml` at 100%.
///
/// The new generated union had no test touching its wire surface at all: the
/// only layer test drives the annotated source
/// (`$FileWalPersistenceDescriptor(...)`), never `fromWire`/`toWire`, so 177 of
/// its mutants survived — every JSON-Pointer literal (`'/boxName'` →
/// `'*boxName'`, `builtin.arith.div`), the `maxDepth = 64` defaults
/// (`builtin.number.negative`), the `depth <= …` / `int <= 1` message text
/// (`builtin.op.leq`), the strict unknown-key scan, the violation lists emptied
/// by `builtin.list.clear`, the `violations.add(...)` deletions
/// (`builtin.function.removeVoidCall*`), the mock-seeder offsets
/// (`builtin.arith.sub` / `arith.add` on `'taskstable-${seed}'`),
/// `_boundaryDescribe`'s null arm and 60-character clip, and the `copyWith`
/// sentinels.
///
/// Every expectation is a value a consumer can depend on, so the row kills the
/// mutants rather than excluding them.
void main() {
  /// Reads the violations of a boundary error, failing if the result is not an
  /// error.
  List<FieldViolation> violationsOf(ZorphyBoundaryResult<Object?> result) {
    final err = result as BoundaryErr<Object?>;
    return err.violations;
  }

  /// Reads the single violation of a boundary error.
  FieldViolation singleViolation(ZorphyBoundaryResult<Object?> result) {
    final violations = violationsOf(result);
    expect(violations, hasLength(1));
    return violations.single;
  }

  const kindChoices =
      'String (one of: in_memory_persistence_descriptor, '
      'hive_ce_persistence_descriptor, sqlite_persistence_descriptor, '
      'file_wal_persistence_descriptor)';

  group('kind dispatch', () {
    test('a missing discriminator reports /kind with a null actual', () {
      final v = singleViolation(ZfaPersistenceDescriptor.fromWire(const {}));
      expect(v.path, '/kind');
      expect(v.expected, kindChoices);
      // `_boundaryDescribe(null)` answers the bare `null` literal.
      expect(v.actual, 'null');
    });

    test('a non-string discriminator keeps its runtime type', () {
      final v = singleViolation(
        ZfaPersistenceDescriptor.fromWire(const {'kind': 7}),
      );
      expect(v.path, '/kind');
      expect(v.expected, kindChoices);
      expect(v.actual, 'int ("7")');
    });

    test('an over-long discriminator is clipped at 60 characters', () {
      final v = singleViolation(
        ZfaPersistenceDescriptor.fromWire({'kind': 'x' * 65}),
      );
      expect(v.actual, 'String ("${'x' * 60}\u2026")');
      expect(v.actual, endsWith('")'));
      expect(v.actual, contains('\u2026'));
    });

    test('each tag dispatches to its own variant', () {
      expect(
        ZfaPersistenceDescriptor.fromWire(const {
          'kind': 'in_memory_persistence_descriptor',
        }).valueOrNull,
        isA<InMemoryPersistenceDescriptor>(),
      );
      expect(
        ZfaPersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 'b',
        }).valueOrNull,
        isA<HiveCePersistenceDescriptor>(),
      );
      expect(
        ZfaPersistenceDescriptor.fromWire(const {
          'kind': 'sqlite_persistence_descriptor',
          'tasksTable': 'a',
          'checkpointsTable': 'b',
          'idempotencyTable': 'c',
          'journalTable': 'd',
          'outboxTable': 'e',
        }).valueOrNull,
        isA<SqlitePersistenceDescriptor>(),
      );
      expect(
        ZfaPersistenceDescriptor.fromWire(const {
          'kind': 'file_wal_persistence_descriptor',
          'directoryPath': '/d',
        }).isOk,
        isFalse,
        reason: 'fileWal cannot decode — see the known-defect group below',
      );
    });

    test('a variant error is propagated unchanged through the union', () {
      final v = singleViolation(
        ZfaPersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 5,
        }),
      );
      expect(v.path, '/boxName');
      expect(v.expected, 'String');
      expect(v.actual, 'int ("5")');
    });
  });

  // Calling each leaf's own fromWire is what makes its PARAMETER DEFAULTS
  // observable: a flipped default (64 -> -64) makes every decode fail, so a
  // plain no-depth decode below pins the default.
  group('leaf entry points decode with their defaults', () {
    test('inMemory decodes from the bare tag', () {
      final r = InMemoryPersistenceDescriptor.fromWire(const {
        'kind': 'in_memory_persistence_descriptor',
      });
      expect(r.isOk, isTrue);
      expect(r.valueOrNull, const InMemoryPersistenceDescriptor());
    });

    test('hiveCe decodes its box name', () {
      final r = HiveCePersistenceDescriptor.fromWire(const {
        'kind': 'hive_ce_persistence_descriptor',
        'boxName': 'b',
      });
      expect(r.isOk, isTrue);
      expect(r.valueOrNull!.boxName, 'b');
    });

    test('sqlite decodes all five tables', () {
      final r = SqlitePersistenceDescriptor.fromWire(const {
        'kind': 'sqlite_persistence_descriptor',
        'tasksTable': 'a',
        'checkpointsTable': 'b',
        'idempotencyTable': 'c',
        'journalTable': 'd',
        'outboxTable': 'e',
      });
      final node = r.valueOrNull!;
      expect(node.tasksTable, 'a');
      expect(node.checkpointsTable, 'b');
      expect(node.idempotencyTable, 'c');
      expect(node.journalTable, 'd');
      expect(node.outboxTable, 'e');
    });

    test('fromJson delegates to fromWire', () {
      expect(
        HiveCePersistenceDescriptor.fromJson(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 'b',
        }).isOk,
        isTrue,
      );
      expect(
        ZfaPersistenceDescriptor.fromJson(const {
          'kind': 'in_memory_persistence_descriptor',
        }).isOk,
        isTrue,
      );
    });
  });

  group('field coercion violations name their own pointer', () {
    test('a non-string boxName reports /boxName', () {
      final v = singleViolation(
        HiveCePersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 5,
        }),
      );
      expect(v.path, '/boxName');
      expect(v.expected, 'String');
      expect(v.actual, 'int ("5")');
    });

    test('a missing boxName reports /boxName with a null actual', () {
      final v = singleViolation(
        HiveCePersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
        }),
      );
      expect(v.path, '/boxName');
      expect(v.actual, 'null');
    });

    test('every sqlite table reports its own pointer when absent', () {
      final violations = violationsOf(
        SqlitePersistenceDescriptor.fromWire(const {
          'kind': 'sqlite_persistence_descriptor',
        }),
      );
      expect(violations.map((v) => v.path).toList(), <String>[
        '/tasksTable',
        '/checkpointsTable',
        '/idempotencyTable',
        '/journalTable',
        '/outboxTable',
      ]);
      expect(violations.every((v) => v.expected == 'String'), isTrue);
      expect(violations.every((v) => v.actual == 'null'), isTrue);
    });

    test('a wrong-typed sqlite table reports its own pointer', () {
      final violations = violationsOf(
        SqlitePersistenceDescriptor.fromWire(const {
          'kind': 'sqlite_persistence_descriptor',
          'tasksTable': 1,
          'checkpointsTable': true,
        }),
      );
      expect(violations.map((v) => v.path).toList(), <String>[
        '/tasksTable',
        '/checkpointsTable',
        '/idempotencyTable',
        '/journalTable',
        '/outboxTable',
      ]);
      expect(violations.first.actual, 'int ("1")');
      expect(violations[1].actual, 'bool ("true")');
    });
  });

  group('depth guard', () {
    test('fromWire refuses depth beyond the default maxDepth of 64', () {
      final v = singleViolation(
        HiveCePersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 'b',
        }, depth: 65),
      );
      expect(v.path, '');
      expect(v.expected, 'depth <= 64');
      expect(v.actual, 'depth 65');
      expect(v.code, 'max_depth_exceeded');
    });

    test('depth == 64 still decodes, so the bound is inclusive', () {
      expect(
        HiveCePersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 'b',
        }, depth: 64).isOk,
        isTrue,
      );
    });

    test('every leaf enforces the guard with its own message', () {
      final cases = <String, ZorphyBoundaryResult<Object?>>{
        'InMemoryPersistenceDescriptor': InMemoryPersistenceDescriptor.fromWire(
          const {'kind': 'in_memory_persistence_descriptor'},
          depth: 65,
        ),
        'HiveCePersistenceDescriptor': HiveCePersistenceDescriptor.fromWire(
          const {'kind': 'hive_ce_persistence_descriptor', 'boxName': 'b'},
          depth: 65,
        ),
        'SqlitePersistenceDescriptor': SqlitePersistenceDescriptor.fromWire(
          const {
            'kind': 'sqlite_persistence_descriptor',
            'tasksTable': 'a',
            'checkpointsTable': 'b',
            'idempotencyTable': 'c',
            'journalTable': 'd',
            'outboxTable': 'e',
          },
          depth: 65,
        ),
        'FileWalPersistenceDescriptor': FileWalPersistenceDescriptor.fromWire(
          const {
            'kind': 'file_wal_persistence_descriptor',
            'directoryPath': '/d',
          },
          depth: 65,
        ),
      };
      for (final entry in cases.entries) {
        final v = singleViolation(entry.value);
        expect(v.expected, 'depth <= 64', reason: entry.key);
        expect(v.actual, 'depth 65', reason: entry.key);
        expect(v.code, 'max_depth_exceeded', reason: entry.key);
      }
    });

    test('the guard reports the caller-supplied maxDepth', () {
      final v = singleViolation(
        InMemoryPersistenceDescriptor.fromWire(
          const {'kind': 'in_memory_persistence_descriptor'},
          depth: 3,
          maxDepth: 2,
        ),
      );
      expect(v.expected, 'depth <= 2');
      expect(v.actual, 'depth 3');
    });

    test('toWire throws the guarded message past maxDepth', () {
      for (final node in <String, ZfaPersistenceDescriptor>{
        'InMemoryPersistenceDescriptor': const InMemoryPersistenceDescriptor(),
        'HiveCePersistenceDescriptor': HiveCePersistenceDescriptor.fromTrusted(
          boxName: 'b',
        ),
        'SqlitePersistenceDescriptor': SqlitePersistenceDescriptor.fromTrusted(
          tasksTable: 'a',
          checkpointsTable: 'b',
          idempotencyTable: 'c',
          journalTable: 'd',
          outboxTable: 'e',
        ),
        'FileWalPersistenceDescriptor':
            FileWalPersistenceDescriptor.fromTrusted(
              directoryPath: '/d',
              schemaVersion: 1,
            ),
      }.entries) {
        expect(
          () => node.value.toWire(depth: 65),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'max_depth_exceeded: depth 65 > maxDepth 64 while encoding '
                  '${node.key}',
            ),
          ),
          reason: node.key,
        );
        // A no-depth encode pins the `maxDepth = 64` default: with -64 the
        // guard fires at depth 0 and this throws.
        expect(() => node.value.toWire(), returnsNormally, reason: node.key);
        expect(
          () => node.value.toWire(depth: 64),
          returnsNormally,
          reason: node.key,
        );
      }
    });
  });

  group('schemaVersion envelope', () {
    Map<String, Object?> hive({Object? version = _absent}) => <String, Object?>{
      'kind': 'hive_ce_persistence_descriptor',
      'boxName': 'b',
      if (version != _absent) 'schemaVersion': version,
    };

    test('absent schemaVersion defaults to the current version', () {
      expect(HiveCePersistenceDescriptor.fromWire(hive()).isOk, isTrue);
    });

    test('a non-int schemaVersion reports /schemaVersion expected int', () {
      final v = singleViolation(
        HiveCePersistenceDescriptor.fromWire(hive(version: '1')),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
      expect(v.actual, 'String ("1")');
    });

    test('schemaVersion above current reports int <= 1', () {
      final v = singleViolation(
        HiveCePersistenceDescriptor.fromWire(hive(version: 2)),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int <= 1');
      expect(v.actual, 'int ("2")');
    });

    test('schemaVersion below current is a no-op and decodes', () {
      expect(
        HiveCePersistenceDescriptor.fromWire(hive(version: 0)).isOk,
        isTrue,
      );
    });

    test('a non-int schemaVersion is reported by every leaf', () {
      for (final entry in <String, ZorphyBoundaryResult<Object?>>{
        'inMemory': InMemoryPersistenceDescriptor.fromWire(const {
          'kind': 'in_memory_persistence_descriptor',
          'schemaVersion': '1',
        }),
        'sqlite': SqlitePersistenceDescriptor.fromWire(const {
          'kind': 'sqlite_persistence_descriptor',
          'tasksTable': 'a',
          'checkpointsTable': 'b',
          'idempotencyTable': 'c',
          'journalTable': 'd',
          'outboxTable': 'e',
          'schemaVersion': '1',
        }),
      }.entries) {
        final v = singleViolation(entry.value);
        expect(v.path, '/schemaVersion', reason: entry.key);
        expect(v.expected, 'int', reason: entry.key);
        expect(v.actual, 'String ("1")', reason: entry.key);
      }

      // fileWal adds its envelope violation AND the known-defect field read, so
      // it is asserted separately (see the KNOWN DEFECT group).
      final wal = violationsOf(
        FileWalPersistenceDescriptor.fromWire(const {
          'kind': 'file_wal_persistence_descriptor',
          'directoryPath': '/d',
          'schemaVersion': '1',
        }),
      );
      expect(wal.first.path, '/schemaVersion');
      expect(wal.first.expected, 'int');
      expect(wal.first.actual, 'String ("1")');
      expect(wal.last.expected, 'int');
      expect(wal.last.actual, 'null');
    });

    test('strict mode strips the envelope key on every leaf', () {
      expect(
        InMemoryPersistenceDescriptor.fromWire(const {
          'kind': 'in_memory_persistence_descriptor',
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      expect(
        SqlitePersistenceDescriptor.fromWire(const {
          'kind': 'sqlite_persistence_descriptor',
          'tasksTable': 'a',
          'checkpointsTable': 'b',
          'idempotencyTable': 'c',
          'journalTable': 'd',
          'outboxTable': 'e',
          'schemaVersion': 1,
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('strict mode strips the envelope key instead of flagging it', () {
      expect(
        HiveCePersistenceDescriptor.fromWire(
          hive(version: 1),
          mode: ZorphyWireMode.strict,
        ).isOk,
        isTrue,
      );
    });

    test('every leaf applies the envelope before reading its fields', () {
      for (final r in <ZorphyBoundaryResult<Object?>>[
        InMemoryPersistenceDescriptor.fromWire(const {
          'kind': 'in_memory_persistence_descriptor',
          'schemaVersion': 2,
        }),
        HiveCePersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 'b',
          'schemaVersion': 2,
        }),
        SqlitePersistenceDescriptor.fromWire(const {
          'kind': 'sqlite_persistence_descriptor',
          'tasksTable': 'a',
          'checkpointsTable': 'b',
          'idempotencyTable': 'c',
          'journalTable': 'd',
          'outboxTable': 'e',
          'schemaVersion': 2,
        }),
      ]) {
        final v = singleViolation(r);
        expect(v.path, '/schemaVersion');
        expect(v.expected, 'int <= 1');
        expect(v.actual, 'int ("2")');
      }
    });
  });

  group('strict mode rejects undeclared keys', () {
    test('tolerant mode ignores them', () {
      expect(
        HiveCePersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 'b',
          'surprise': 1,
        }).isOk,
        isTrue,
      );
    });

    test('strict mode reports the undeclared key under its pointer', () {
      final v = singleViolation(
        HiveCePersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 'b',
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.expected, 'a declared field');
      expect(v.actual, 'unknown key');
      expect(v.code, 'unknown_field');
    });

    test('each leaf accepts its own declared key set under strict mode', () {
      expect(
        InMemoryPersistenceDescriptor.fromWire(const {
          'kind': 'in_memory_persistence_descriptor',
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      expect(
        HiveCePersistenceDescriptor.fromWire(const {
          'kind': 'hive_ce_persistence_descriptor',
          'boxName': 'b',
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
      expect(
        SqlitePersistenceDescriptor.fromWire(const {
          'kind': 'sqlite_persistence_descriptor',
          'tasksTable': 'a',
          'checkpointsTable': 'b',
          'idempotencyTable': 'c',
          'journalTable': 'd',
          'outboxTable': 'e',
        }, mode: ZorphyWireMode.strict).isOk,
        isTrue,
      );
    });

    test('inMemory strict reports an undeclared key', () {
      final v = singleViolation(
        InMemoryPersistenceDescriptor.fromWire(const {
          'kind': 'in_memory_persistence_descriptor',
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.expected, 'a declared field');
      expect(v.actual, 'unknown key');
      expect(v.code, 'unknown_field');
    });

    test('a strict violation on sqlite names the offending key', () {
      final v = singleViolation(
        SqlitePersistenceDescriptor.fromWire(const {
          'kind': 'sqlite_persistence_descriptor',
          'tasksTable': 'a',
          'checkpointsTable': 'b',
          'idempotencyTable': 'c',
          'journalTable': 'd',
          'outboxTable': 'e',
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(v.path, '/surprise');
      expect(v.code, 'unknown_field');
    });
  });

  group('toWire shapes', () {
    test('each variant writes its kind discriminator', () {
      expect(const InMemoryPersistenceDescriptor().toWire(), {
        'kind': 'in_memory_persistence_descriptor',
      });
      expect(HiveCePersistenceDescriptor.fromTrusted(boxName: 'b').toWire(), {
        'kind': 'hive_ce_persistence_descriptor',
        'boxName': 'b',
      });
      expect(
        SqlitePersistenceDescriptor.fromTrusted(
          tasksTable: 'a',
          checkpointsTable: 'b',
          idempotencyTable: 'c',
          journalTable: 'd',
          outboxTable: 'e',
        ).toWire(),
        {
          'kind': 'sqlite_persistence_descriptor',
          'tasksTable': 'a',
          'checkpointsTable': 'b',
          'idempotencyTable': 'c',
          'journalTable': 'd',
          'outboxTable': 'e',
        },
      );
      expect(
        FileWalPersistenceDescriptor.fromTrusted(
          directoryPath: '/d',
          schemaVersion: 2,
        ).toWire(),
        {
          'kind': 'file_wal_persistence_descriptor',
          'directoryPath': '/d',
          'schemaVersion': 2,
        },
      );
    });

    test('toJson delegates to toWire', () {
      expect(HiveCePersistenceDescriptor.fromTrusted(boxName: 'b').toJson(), {
        'kind': 'hive_ce_persistence_descriptor',
        'boxName': 'b',
      });
    });

    test('a wired node round-trips back through fromWire', () {
      for (final node in <ZfaPersistenceDescriptor>[
        const InMemoryPersistenceDescriptor(),
        HiveCePersistenceDescriptor.fromTrusted(boxName: 'b'),
        SqlitePersistenceDescriptor.fromTrusted(
          tasksTable: 'a',
          checkpointsTable: 'b',
          idempotencyTable: 'c',
          journalTable: 'd',
          outboxTable: 'e',
        ),
      ]) {
        expect(
          ZfaPersistenceDescriptor.fromWire(node.toWire()).valueOrNull,
          node,
          reason: '${node.runtimeType}',
        );
      }
    });
  });

  group('union pointer resolution', () {
    const pointers = <String, Type>{
      '/boxName': HiveCePersistenceDescriptor,
      '/tasksTable': SqlitePersistenceDescriptor,
      '/checkpointsTable': SqlitePersistenceDescriptor,
      '/idempotencyTable': SqlitePersistenceDescriptor,
      '/journalTable': SqlitePersistenceDescriptor,
      '/outboxTable': SqlitePersistenceDescriptor,
      '/directoryPath': FileWalPersistenceDescriptor,
      '/schemaVersion': FileWalPersistenceDescriptor,
    };

    test('every declared pointer resolves and reports its own path', () {
      for (final pointer in pointers.keys) {
        final lens = ZfaPersistenceDescriptor.resolvePath(pointer);
        expect(lens, isNotNull, reason: pointer);
        expect(lens!.path, pointer, reason: pointer);
      }
    });

    test('an unknown or unrooted pointer resolves to null', () {
      expect(ZfaPersistenceDescriptor.resolvePath('/nope'), isNull);
      expect(ZfaPersistenceDescriptor.resolvePath('boxName'), isNull);
      expect(ZfaPersistenceDescriptor.resolvePath(''), isNull);
      expect(ZfaPersistenceDescriptor.resolvePath('/kind'), isNull);
    });

    test('a pointer reads only the variant that declares it', () {
      final boxName = ZfaPersistenceDescriptor.resolvePath('/boxName')!;
      expect(
        boxName.get(HiveCePersistenceDescriptor.fromTrusted(boxName: 'z')),
        'z',
      );
      expect(boxName.get(const InMemoryPersistenceDescriptor()), isNull);
      final schema = ZfaPersistenceDescriptor.resolvePath('/schemaVersion')!;
      expect(
        schema.get(
          FileWalPersistenceDescriptor.fromTrusted(
            directoryPath: '/d',
            schemaVersion: 1,
          ),
        ),
        1,
      );
      expect(
        schema.get(HiveCePersistenceDescriptor.fromTrusted(boxName: 'z')),
        isNull,
      );
    });

    test('a pointer writes through copyWith, and leaves others alone', () {
      final boxName = ZfaPersistenceDescriptor.resolvePath('/boxName')!;
      expect(
        boxName.set(HiveCePersistenceDescriptor.fromTrusted(boxName: 'z'), 'w'),
        HiveCePersistenceDescriptor.fromTrusted(boxName: 'w'),
      );
      final inMemory = const InMemoryPersistenceDescriptor();
      expect(boxName.set(inMemory, 'w'), same(inMemory));
      final schema = ZfaPersistenceDescriptor.resolvePath('/schemaVersion')!;
      expect(
        schema.set(
          FileWalPersistenceDescriptor.fromTrusted(
            directoryPath: '/d',
            schemaVersion: 1,
          ),
          3,
        ),
        FileWalPersistenceDescriptor.fromTrusted(
          directoryPath: '/d',
          schemaVersion: 3,
        ),
      );
      for (final pointer in <String>[
        '/tasksTable',
        '/checkpointsTable',
        '/idempotencyTable',
        '/journalTable',
        '/outboxTable',
      ]) {
        final lens = ZfaPersistenceDescriptor.resolvePath(pointer)!;
        final node = SqlitePersistenceDescriptor.fromTrusted(
          tasksTable: 'a',
          checkpointsTable: 'b',
          idempotencyTable: 'c',
          journalTable: 'd',
          outboxTable: 'e',
        );
        expect(lens.get(node), isNotNull, reason: pointer);
        expect(lens.set(node, 'x'), isNot(same(node)), reason: pointer);
      }
      final directory = ZfaPersistenceDescriptor.resolvePath('/directoryPath')!;
      expect(
        directory.get(
          FileWalPersistenceDescriptor.fromTrusted(
            directoryPath: '/d',
            schemaVersion: 1,
          ),
        ),
        '/d',
      );
    });
  });

  group('per-variant pointer resolution', () {
    test('inMemory carries no pointer', () {
      expect(InMemoryPersistenceDescriptor.resolvePath('/boxName'), isNull);
      expect(InMemoryPersistenceDescriptor.resolvePath('/anything'), isNull);
    });

    test('hiveCe resolves only /boxName', () {
      final lens = HiveCePersistenceDescriptor.resolvePath('/boxName');
      expect(lens?.path, '/boxName');
      expect(HiveCePersistenceDescriptor.resolvePath('/tasksTable'), isNull);
      final node = HiveCePersistenceDescriptor.fromTrusted(boxName: 'b');
      expect(lens!.get(node), 'b');
      expect(lens.set(node, 'c').boxName, 'c');
    });

    test('sqlite resolves each of its five tables', () {
      const pointers = <String>[
        '/tasksTable',
        '/checkpointsTable',
        '/idempotencyTable',
        '/journalTable',
        '/outboxTable',
      ];
      final node = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'a',
        checkpointsTable: 'b',
        idempotencyTable: 'c',
        journalTable: 'd',
        outboxTable: 'e',
      );
      for (final pointer in pointers) {
        final lens = SqlitePersistenceDescriptor.resolvePath(pointer);
        expect(lens?.path, pointer, reason: pointer);
        expect(lens!.get(node), isNotNull, reason: pointer);
      }
      expect(SqlitePersistenceDescriptor.resolvePath('/boxName'), isNull);
    });

    test('fileWal resolves /directoryPath and /schemaVersion', () {
      final node = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: '/d',
        schemaVersion: 4,
      );
      final directory = FileWalPersistenceDescriptor.resolvePath(
        '/directoryPath',
      );
      expect(directory?.path, '/directoryPath');
      expect(directory!.get(node), '/d');
      final schema = FileWalPersistenceDescriptor.resolvePath('/schemaVersion');
      expect(schema?.path, '/schemaVersion');
      expect(schema!.get(node), 4);
      expect(schema.set(node, 9).schemaVersion, 9);
      expect(FileWalPersistenceDescriptor.resolvePath('/boxName'), isNull);
    });
  });

  group('typed lenses and field descriptors', () {
    test('each typed lens carries its own pointer and reads its field', () {
      expect(HiveCePersistenceDescriptor.lenses.boxName.path, '/boxName');
      final hive = HiveCePersistenceDescriptor.fromTrusted(boxName: 'b');
      expect(HiveCePersistenceDescriptor.lenses.boxName.get(hive), 'b');
      expect(
        HiveCePersistenceDescriptor.lenses.boxName.set(hive, 'c').boxName,
        'c',
      );

      final sqlite = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'a',
        checkpointsTable: 'b',
        idempotencyTable: 'c',
        journalTable: 'd',
        outboxTable: 'e',
      );
      final sqliteLenses = SqlitePersistenceDescriptor.lenses;
      expect(sqliteLenses.tasksTable.path, '/tasksTable');
      expect(sqliteLenses.checkpointsTable.path, '/checkpointsTable');
      expect(sqliteLenses.idempotencyTable.path, '/idempotencyTable');
      expect(sqliteLenses.journalTable.path, '/journalTable');
      expect(sqliteLenses.outboxTable.path, '/outboxTable');
      expect(sqliteLenses.tasksTable.get(sqlite), 'a');
      expect(sqliteLenses.outboxTable.get(sqlite), 'e');
      expect(sqliteLenses.outboxTable.set(sqlite, 'z').outboxTable, 'z');

      final wal = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: '/d',
        schemaVersion: 2,
      );
      final walLenses = FileWalPersistenceDescriptor.lenses;
      expect(walLenses.directoryPath.path, '/directoryPath');
      expect(walLenses.schemaVersion.path, '/schemaVersion');
      expect(walLenses.directoryPath.get(wal), '/d');
      expect(walLenses.schemaVersion.get(wal), 2);
      expect(walLenses.schemaVersion.set(wal, 7).schemaVersion, 7);
    });

    test('field descriptors name, key and point at the same field', () {
      expect(HiveCePersistenceDescriptorFields.boxName.name, 'boxName');
      expect(HiveCePersistenceDescriptorFields.boxName.jsonKey, 'boxName');
      expect(HiveCePersistenceDescriptorFields.boxName.pointer, '/boxName');
      expect(HiveCePersistenceDescriptorFields.all, hasLength(1));

      expect(
        SqlitePersistenceDescriptorFields.tasksTable.pointer,
        '/tasksTable',
      );
      expect(
        SqlitePersistenceDescriptorFields.checkpointsTable.pointer,
        '/checkpointsTable',
      );
      expect(
        SqlitePersistenceDescriptorFields.idempotencyTable.pointer,
        '/idempotencyTable',
      );
      expect(
        SqlitePersistenceDescriptorFields.journalTable.pointer,
        '/journalTable',
      );
      expect(
        SqlitePersistenceDescriptorFields.outboxTable.pointer,
        '/outboxTable',
      );
      expect(
        SqlitePersistenceDescriptorFields.tasksTable.jsonKey,
        'tasksTable',
      );
      expect(SqlitePersistenceDescriptorFields.all, hasLength(5));

      expect(
        FileWalPersistenceDescriptorFields.directoryPath.pointer,
        '/directoryPath',
      );
      expect(
        FileWalPersistenceDescriptorFields.schemaVersion.pointer,
        '/schemaVersion',
      );
      expect(
        FileWalPersistenceDescriptorFields.schemaVersion.jsonKey,
        'schemaVersion',
      );
      expect(FileWalPersistenceDescriptorFields.all, hasLength(2));
    });

    test('a field descriptor reads and writes through its own accessors', () {
      final hive = HiveCePersistenceDescriptor.fromTrusted(boxName: 'b');
      expect(HiveCePersistenceDescriptorFields.boxName.get(hive), 'b');
      expect(
        HiveCePersistenceDescriptorFields.boxName.set(hive, 'c').boxName,
        'c',
      );
      final sqlite = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'a',
        checkpointsTable: 'b',
        idempotencyTable: 'c',
        journalTable: 'd',
        outboxTable: 'e',
      );
      expect(SqlitePersistenceDescriptorFields.journalTable.get(sqlite), 'd');
      expect(
        SqlitePersistenceDescriptorFields.journalTable
            .set(sqlite, 'q')
            .journalTable,
        'q',
      );
      final wal = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: '/d',
        schemaVersion: 2,
      );
      expect(FileWalPersistenceDescriptorFields.schemaVersion.get(wal), 2);
      expect(FileWalPersistenceDescriptorFields.directoryPath.get(wal), '/d');
    });
  });

  group('copyWith sentinels', () {
    test('an explicit null keeps the current value', () {
      expect(
        HiveCePersistenceDescriptor.fromTrusted(boxName: 'x')
            .copyWith(boxName: null)
            .boxName,
        'x',
      );
      final sqlite = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'a',
        checkpointsTable: 'b',
        idempotencyTable: 'c',
        journalTable: 'd',
        outboxTable: 'e',
      );
      expect(sqlite.copyWith(tasksTable: null).tasksTable, 'a');
      expect(sqlite.copyWith().tasksTable, 'a');
      final wal = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: '/a',
        schemaVersion: 5,
      );
      expect(wal.copyWith(directoryPath: null).directoryPath, '/a');
      expect(wal.copyWith(schemaVersion: null).schemaVersion, 5);
    });

    test('a supplied value replaces', () {
      expect(
        HiveCePersistenceDescriptor.fromTrusted(boxName: 'x')
            .copyWith(boxName: 'y')
            .boxName,
        'y',
      );
      final sqlite = SqlitePersistenceDescriptor.fromTrusted(
        tasksTable: 'a',
        checkpointsTable: 'b',
        idempotencyTable: 'c',
        journalTable: 'd',
        outboxTable: 'e',
      );
      expect(sqlite.copyWith(tasksTable: 'z').tasksTable, 'z');
      final wal = FileWalPersistenceDescriptor.fromTrusted(
        directoryPath: '/a',
        schemaVersion: 5,
      );
      expect(wal.copyWith(directoryPath: '/b').directoryPath, '/b');
      expect(wal.copyWith(schemaVersion: 6).schemaVersion, 6);
    });
  });

  group('mock seeders', () {
    test('a variant list defaults to ten entries and honours a count', () {
      expect(ZfaPersistenceDescriptorMockData.list(), hasLength(10));
      expect(InMemoryPersistenceDescriptorMockData.list(), hasLength(10));
      expect(HiveCePersistenceDescriptorMockData.list(), hasLength(10));
      expect(SqlitePersistenceDescriptorMockData.list(), hasLength(10));
      expect(FileWalPersistenceDescriptorMockData.list(), hasLength(10));
      expect(ZfaPersistenceDescriptorMockData.list(count: 3), hasLength(3));
      expect(ZfaPersistenceDescriptorMockData.list(count: 0), isEmpty);
    });

    test('the union rotation covers every variant', () {
      expect(
        ZfaPersistenceDescriptorMockData.list(count: 8)
            .map((d) => d.runtimeType)
            .toList(),
        <Type>[
          InMemoryPersistenceDescriptor,
          HiveCePersistenceDescriptor,
          SqlitePersistenceDescriptor,
          FileWalPersistenceDescriptor,
          InMemoryPersistenceDescriptor,
          HiveCePersistenceDescriptor,
          SqlitePersistenceDescriptor,
          FileWalPersistenceDescriptor,
        ],
      );
    });

    test('hiveCe seeds its box name from the seed', () {
      expect(
        HiveCePersistenceDescriptorMockData.single(seed: 0).boxName,
        'boxname-0',
      );
      expect(
        HiveCePersistenceDescriptorMockData.single(seed: 4).boxName,
        'boxname-4',
      );
    });

    test('sqlite seeds each table from the seed', () {
      final node = SqlitePersistenceDescriptorMockData.single(seed: 2);
      expect(node.tasksTable, 'taskstable-2');
      expect(node.checkpointsTable, 'checkpointstable-2');
      expect(node.idempotencyTable, 'idempotencytable-2');
      expect(node.journalTable, 'journaltable-2');
      expect(node.outboxTable, 'outboxtable-2');
      expect(
        SqlitePersistenceDescriptorMockData.list(count: 2)
            .map((n) => n.tasksTable)
            .toList(),
        <String>['taskstable-0', 'taskstable-1'],
      );
    });

    test('fileWal seeds its path and its schema version', () {
      expect(
        FileWalPersistenceDescriptorMockData.single(seed: 0).directoryPath,
        'directorypath-0',
      );
      expect(
        FileWalPersistenceDescriptorMockData.single(seed: 3).directoryPath,
        'directorypath-3',
      );
      // `seed % 97 + 327`: both the offset and the modulo are pinned, so an
      // `arith.add`/`arith.sub`/`number.negative` mutant changes the value.
      expect(
        FileWalPersistenceDescriptorMockData.single(seed: 0).schemaVersion,
        327,
      );
      expect(
        FileWalPersistenceDescriptorMockData.single(seed: 1).schemaVersion,
        328,
      );
      expect(
        FileWalPersistenceDescriptorMockData.single(seed: 97).schemaVersion,
        327,
      );
    });

    test('inMemory carries no fields', () {
      expect(
        InMemoryPersistenceDescriptorMockData.single(seed: 5),
        const InMemoryPersistenceDescriptor(),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // KNOWN DEFECT — do not treat these expectations as the intended contract.
  //
  // `FileWalPersistenceDescriptor` declares `schemaVersion` as a REAL field, but
  // zorphy's boundary emitter strips `schemaVersion` from the payload
  // unconditionally (`boundary_codec_emitter.dart`, the envelope block), so the
  // field read afterwards always sees null. `fromWire` therefore fails for
  // EVERY input — with a version, without one, even when the envelope check
  // itself passed — and this variant can never be decoded from the wire.
  //
  // These assertions pin the current behaviour so the mutants are killed and
  // the gap is impossible to overlook; they are NOT an endorsement. The real fix
  // is in zorphy (skip the strip when the node declares the field), after which
  // this group's expectations must be replaced with a successful round-trip.
  // ---------------------------------------------------------------------------
  group('KNOWN DEFECT: fileWal cannot decode its declared schemaVersion', () {
    test('a well-formed payload still reports /schemaVersion as null', () {
      final violations = violationsOf(
        FileWalPersistenceDescriptor.fromWire(const {
          'kind': 'file_wal_persistence_descriptor',
          'directoryPath': '/d',
          'schemaVersion': 1,
        }),
      );
      expect(violations, hasLength(1));
      expect(violations.single.path, '/schemaVersion');
      expect(violations.single.expected, 'int');
      expect(violations.single.actual, 'null');
      expect(violations.single.code, isNull);
    });

    test('omitting the version fails the same way', () {
      final v = singleViolation(
        FileWalPersistenceDescriptor.fromWire(const {
          'kind': 'file_wal_persistence_descriptor',
          'directoryPath': '/d',
        }),
      );
      expect(v.path, '/schemaVersion');
      expect(v.expected, 'int');
      expect(v.actual, 'null');
    });

    test('the envelope check runs first and adds its own violation', () {
      // The envelope sees the declared value before the strip, so a version
      // above current is reported — and the field read still fails after it.
      final violations = violationsOf(
        FileWalPersistenceDescriptor.fromWire(const {
          'kind': 'file_wal_persistence_descriptor',
          'directoryPath': '/d',
          'schemaVersion': 2,
        }),
      );
      expect(violations.map((v) => v.expected).toList(), <String>[
        'int <= 1',
        'int',
      ]);
      expect(violations.map((v) => v.path).toList(), <String>[
        '/schemaVersion',
        '/schemaVersion',
      ]);
      expect(violations.first.actual, 'int ("2")');
      expect(violations.last.actual, 'null');
    });

    test('strict mode reports the unknown key alongside the defect', () {
      final violations = violationsOf(
        FileWalPersistenceDescriptor.fromWire(const {
          'kind': 'file_wal_persistence_descriptor',
          'directoryPath': '/d',
          'surprise': 1,
        }, mode: ZorphyWireMode.strict),
      );
      expect(violations.first.path, '/surprise');
      expect(violations.first.code, 'unknown_field');
      expect(violations.last.path, '/schemaVersion');
      expect(violations.last.actual, 'null');
    });

    test('a missing directoryPath reports both failures', () {
      final violations = violationsOf(
        FileWalPersistenceDescriptor.fromWire(const {
          'kind': 'file_wal_persistence_descriptor',
        }),
      );
      expect(violations.map((v) => v.path).toList(), <String>[
        '/directoryPath',
        '/schemaVersion',
      ]);
      expect(violations.every((v) => v.actual == 'null'), isTrue);
    });

    test('toWire still emits the field the decode cannot read', () {
      expect(
        FileWalPersistenceDescriptor.fromTrusted(
          directoryPath: '/d',
          schemaVersion: 1,
        ).toWire(),
        {
          'kind': 'file_wal_persistence_descriptor',
          'directoryPath': '/d',
          'schemaVersion': 1,
        },
      );
    });
  });
}

/// Sentinel distinguishing "argument omitted" from an explicit `null`.
const Object _absent = Object();
