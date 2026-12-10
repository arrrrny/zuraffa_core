import 'dart:convert';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

/// ZFC-020 — the Layer 3 self-host descriptor vocabulary the Layer 2 factories
/// consume (`ZfaLayerSpec` + sub-descriptors).
///
/// `ZfaPersistenceDescriptor` is a sealed Zorphy union (zuraffa_core#76, row
/// 6): it carries per-target metadata, so a bare enum can no longer express
/// it. The other variant descriptors stay enums (value semantics, exhaustive
/// switches); the structural descriptors are `@immutable` value objects.
/// These tests pin the variant sets, the value semantics and the field wiring.
void main() {
  group('ZfaPersistenceDescriptor (sealed Zorphy union, #76 row 6)', () {
    test('inMemory carries no metadata and has value equality', () {
      const a = ZfaPersistenceDescriptor.inMemory();
      const b = ZfaPersistenceDescriptor.inMemory();
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isA<InMemoryPersistenceDescriptor>());
    });

    test('hiveCe carries its box name', () {
      const d = ZfaPersistenceDescriptor.hiveCe(boxName: 'zfa_box');
      expect(d, isA<HiveCePersistenceDescriptor>());
      expect((d as HiveCePersistenceDescriptor).boxName, 'zfa_box');
      expect(
        d,
        equals(const ZfaPersistenceDescriptor.hiveCe(boxName: 'zfa_box')),
      );
      expect(
        d,
        isNot(equals(const ZfaPersistenceDescriptor.hiveCe(boxName: 'other'))),
      );
    });

    test('sqlite carries its table names with the kernel defaults', () {
      final d = ZfaPersistenceDescriptor.sqlite();
      final s = d as SqlitePersistenceDescriptor;
      expect(s.tasksTable, 'zfa_tasks');
      expect(s.checkpointsTable, 'zfa_task_checkpoints');
      expect(s.idempotencyTable, 'zfa_idempotency');
      expect(s.journalTable, 'zfa_wal_journal');
      expect(s.outboxTable, 'zfa_sync_outbox');
      expect(
        d,
        equals(
          ZfaPersistenceDescriptor.sqlite(
            tasksTable: 'zfa_tasks',
            checkpointsTable: 'zfa_task_checkpoints',
            idempotencyTable: 'zfa_idempotency',
            journalTable: 'zfa_wal_journal',
            outboxTable: 'zfa_sync_outbox',
          ),
        ),
      );
    });

    test('sqlite lets a host override every table name', () {
      final d = ZfaPersistenceDescriptor.sqlite(
        tasksTable: 't1',
        checkpointsTable: 't2',
        idempotencyTable: 't3',
        journalTable: 't4',
        outboxTable: 't5',
      );
      final s = d as SqlitePersistenceDescriptor;
      expect(s.tasksTable, 't1');
      expect(s.outboxTable, 't5');
      expect(d, isNot(equals(ZfaPersistenceDescriptor.sqlite())));
    });

    test('fileWal carries its directory and defaults schemaVersion to 1', () {
      final d = ZfaPersistenceDescriptor.fileWal(directoryPath: '/tmp/wal');
      final f = d as FileWalPersistenceDescriptor;
      expect(f.directoryPath, '/tmp/wal');
      expect(f.schemaVersion, 1);
      expect(
        d,
        isNot(
          equals(
            ZfaPersistenceDescriptor.fileWal(
              directoryPath: '/tmp/wal',
              schemaVersion: 2,
            ),
          ),
        ),
      );
    });

    test('a switch over the union is exhaustive over the four targets', () {
      // Compiles only because the union is sealed and all four leaves are
      // covered — a fifth target added without a leaf fails HERE.
      String describe(ZfaPersistenceDescriptor d) => switch (d) {
        InMemoryPersistenceDescriptor() => 'inMemory',
        HiveCePersistenceDescriptor(:final boxName) => 'hiveCe:$boxName',
        SqlitePersistenceDescriptor(:final tasksTable) => 'sqlite:$tasksTable',
        FileWalPersistenceDescriptor(:final directoryPath) =>
          'fileWal:$directoryPath',
      };
      expect(describe(const ZfaPersistenceDescriptor.inMemory()), 'inMemory');
      expect(
        describe(const ZfaPersistenceDescriptor.hiveCe(boxName: 'b')),
        'hiveCe:b',
      );
      expect(describe(ZfaPersistenceDescriptor.sqlite()), 'sqlite:zfa_tasks');
      expect(
        describe(ZfaPersistenceDescriptor.fileWal(directoryPath: '/w')),
        'fileWal:/w',
      );
    });

    test(
      'the union is closed: no value is a bare ZfaPersistenceDescriptor',
      () {
        const d = ZfaPersistenceDescriptor.inMemory();
        expect(d.runtimeType, isNot(ZfaPersistenceDescriptor));
        expect(d.runtimeType, InMemoryPersistenceDescriptor);
      },
    );
  });

  group('hand-written Zorphy source leaves (zuraffa_core#76 row 6)', () {
    // The public `ZfaPersistenceDescriptor.*` factories build the GENERATED
    // leaves; the hand-written `$`-prefixed source leaves are the Zorphy
    // declarations those are generated from. Construct each one at runtime
    // (non-const) so its const constructor body is executed — a const-only
    // invocation is folded at compile time and records no coverage.
    test('each source leaf constructs with its declared fields', () {
      final inMemory = $InMemoryPersistenceDescriptor();
      final hiveCe = $HiveCePersistenceDescriptor(boxName: 'zfa_box');
      final sqlite = $SqlitePersistenceDescriptor();
      final fileWal = $FileWalPersistenceDescriptor(directoryPath: '/tmp/wal');
      expect(inMemory, isA<$InMemoryPersistenceDescriptor>());
      expect(hiveCe.boxName, 'zfa_box');
      expect(sqlite.tasksTable, 'zfa_tasks');
      expect(fileWal.directoryPath, '/tmp/wal');
      expect(fileWal.schemaVersion, 1);
    });

    test('hiveCe carries its box name', () {
      const d = ZfaPersistenceDescriptor.hiveCe(boxName: 'zfa_box');
      expect(d, isA<HiveCePersistenceDescriptor>());
      expect((d as HiveCePersistenceDescriptor).boxName, 'zfa_box');
      expect(
        d,
        equals(const ZfaPersistenceDescriptor.hiveCe(boxName: 'zfa_box')),
      );
      expect(
        d,
        isNot(equals(const ZfaPersistenceDescriptor.hiveCe(boxName: 'other'))),
      );
    });

    test('sqlite carries its table names with the kernel defaults', () {
      final d = ZfaPersistenceDescriptor.sqlite();
      final s = d as SqlitePersistenceDescriptor;
      expect(s.tasksTable, 'zfa_tasks');
      expect(s.checkpointsTable, 'zfa_task_checkpoints');
      expect(s.idempotencyTable, 'zfa_idempotency');
      expect(s.journalTable, 'zfa_wal_journal');
      expect(s.outboxTable, 'zfa_sync_outbox');
      expect(
        d,
        equals(
          ZfaPersistenceDescriptor.sqlite(
            tasksTable: 'zfa_tasks',
            checkpointsTable: 'zfa_task_checkpoints',
            idempotencyTable: 'zfa_idempotency',
            journalTable: 'zfa_wal_journal',
            outboxTable: 'zfa_sync_outbox',
          ),
        ),
      );
    });

    test('sqlite lets a host override every table name', () {
      final d = ZfaPersistenceDescriptor.sqlite(
        tasksTable: 't1',
        checkpointsTable: 't2',
        idempotencyTable: 't3',
        journalTable: 't4',
        outboxTable: 't5',
      );
      final s = d as SqlitePersistenceDescriptor;
      expect(s.tasksTable, 't1');
      expect(s.outboxTable, 't5');
      expect(d, isNot(equals(ZfaPersistenceDescriptor.sqlite())));
    });

    test('fileWal carries its directory and defaults schemaVersion to 1', () {
      final d = ZfaPersistenceDescriptor.fileWal(directoryPath: '/tmp/wal');
      final f = d as FileWalPersistenceDescriptor;
      expect(f.directoryPath, '/tmp/wal');
      expect(f.schemaVersion, 1);
      expect(
        d,
        isNot(
          equals(
            ZfaPersistenceDescriptor.fileWal(
              directoryPath: '/tmp/wal',
              schemaVersion: 2,
            ),
          ),
        ),
      );
    });

    test('a switch over the union is exhaustive over the four targets', () {
      // Compiles only because the union is sealed and all four leaves are
      // covered — a fifth target added without a leaf fails HERE.
      String describe(ZfaPersistenceDescriptor d) => switch (d) {
        InMemoryPersistenceDescriptor() => 'inMemory',
        HiveCePersistenceDescriptor(:final boxName) => 'hiveCe:$boxName',
        SqlitePersistenceDescriptor(:final tasksTable) => 'sqlite:$tasksTable',
        FileWalPersistenceDescriptor(:final directoryPath) =>
          'fileWal:$directoryPath',
      };
      expect(describe(const ZfaPersistenceDescriptor.inMemory()), 'inMemory');
      expect(
        describe(const ZfaPersistenceDescriptor.hiveCe(boxName: 'b')),
        'hiveCe:b',
      );
      expect(describe(ZfaPersistenceDescriptor.sqlite()), 'sqlite:zfa_tasks');
      expect(
        describe(ZfaPersistenceDescriptor.fileWal(directoryPath: '/w')),
        'fileWal:/w',
      );
    });

    test(
      'the union is closed: no value is a bare ZfaPersistenceDescriptor',
      () {
        const d = ZfaPersistenceDescriptor.inMemory();
        expect(d.runtimeType, isNot(ZfaPersistenceDescriptor));
        expect(d.runtimeType, InMemoryPersistenceDescriptor);
      },
    );
  });

  group('ZfaCapabilityDescriptor', () {
    test('declares exactly the eight capabilities', () {
      expect(ZfaCapabilityDescriptor.values, <ZfaCapabilityDescriptor>[
        ZfaCapabilityDescriptor.clock,
        ZfaCapabilityDescriptor.randomId,
        ZfaCapabilityDescriptor.cryptoHash,
        ZfaCapabilityDescriptor.i18n,
        ZfaCapabilityDescriptor.session,
        ZfaCapabilityDescriptor.idempotencyOwner,
        ZfaCapabilityDescriptor.scheduler,
        ZfaCapabilityDescriptor.keyValueStore,
      ]);
    });
  });

  group('ZfaLinkDescriptor', () {
    test('declares exactly the three transports', () {
      expect(ZfaLinkDescriptor.values, <ZfaLinkDescriptor>[
        ZfaLinkDescriptor.inProcess,
        ZfaLinkDescriptor.isolate,
        ZfaLinkDescriptor.socket,
      ]);
    });
  });

  group('ZfaDiBootstrapDescriptor', () {
    test('value equality, hashCode and toString reflect the fields', () {
      // Non-const instances: distinct objects with equal fields, so `identical`
      // is false and the field comparison (not the identity short-circuit) runs.
      final a = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.eager(),
        recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
      );
      final b = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.eager(),
        recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
      );
      final lazy = ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.lazy(),
        recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      // Pins the field order: a swapped-argument hash would differ.
      expect(
        a.hashCode,
        Object.hash(
          'bootstrap',
          ZfaSingletonPolicy.eager(),
          ZfaRecoveryPolicy.recoverOnStartup(),
        ),
      );
      expect(a.singletonPolicy, ZfaSingletonPolicy.eager());
      expect(a.recoveryPolicy, ZfaRecoveryPolicy.recoverOnStartup());
      expect(a, isNot(lazy));
      expect(a, isNot(Object()));
      expect(a.toString(), contains('bootstrap'));
    });
  });

  group('ZfaTestingContract', () {
    test('value equality, hashCode and toString reflect the fields', () {
      final a = ZfaTestingContract.fromTrusted(
        injectFakes: true,
        deterministicClock: true,
      );
      final b = ZfaTestingContract.fromTrusted(
        injectFakes: true,
        deterministicClock: true,
      );
      final lean = ZfaTestingContract.fromTrusted(
        deterministicClock: false,
        injectFakes: true,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      // A field-differing instance pins the hash argument order (both defaults
      // are `true`, so a symmetric pair would survive an argument swap).
      expect(lean.hashCode, Object.hash(true, false));
      expect(a.injectFakes, isTrue);
      expect(a.deterministicClock, isTrue);
      expect(a, isNot(lean));
      expect(a.toString(), contains('injectFakes'));
    });
  });

  group('ZfaWidgetBridgeDescriptor', () {
    test('value equality, hashCode and toString reflect the fields', () {
      final a = ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'app',
        hotReload: true,
      );
      final b = ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'app',
        hotReload: true,
      );
      final cold = ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'app',
        hotReload: false,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.hashCode, Object.hash('app', true));
      expect(a.hotReload, isTrue);
      expect(a, isNot(cold));
      expect(a.toString(), contains('app'));
    });
  });

  group('ZfaLayerSpec', () {
    final spec = ZfaLayerSpec.fromTrusted(
      publicExports: <String>['ZfaLayerSpec', 'ClockService'],
      persistence: ZfaPersistenceDescriptor.sqlite(),
      capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
      links: ZfaLinkDescriptor.isolate,
      diContract: ZfaDiBootstrapDescriptor.fromTrusted(
        entrypoint: 'bootstrap',
        singletonPolicy: ZfaSingletonPolicy.eager(),
        recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
      ),
      testingContract: ZfaTestingContract.fromTrusted(
        injectFakes: true,
        deterministicClock: true,
      ),
      flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
        mountPoint: 'app',
        hotReload: true,
      ),
    );

    test('wires every sub-descriptor through', () {
      expect(spec.publicExports, <String>['ZfaLayerSpec', 'ClockService']);
      expect(spec.persistence, ZfaPersistenceDescriptor.sqlite());
      expect(spec.capabilities, <ZfaCapabilityDescriptor>[
        ZfaCapabilityDescriptor.clock,
      ]);
      expect(spec.links, ZfaLinkDescriptor.isolate);
      expect(
        spec.diContract,
        const ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'bootstrap',
          singletonPolicy: ZfaSingletonPolicy.eager(),
          recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
        ),
      );
      expect(
        spec.testingContract,
        const ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
      );
      expect(
        spec.flutterBridge,
        const ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'app',
          hotReload: true,
        ),
      );
    });

    test('value equality compares the export list structurally', () {
      final same = ZfaLayerSpec.fromTrusted(
        publicExports: <String>['ZfaLayerSpec', 'ClockService'],
        persistence: ZfaPersistenceDescriptor.sqlite(),
        capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
        links: ZfaLinkDescriptor.isolate,
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'bootstrap',
          singletonPolicy: ZfaSingletonPolicy.eager(),
          recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
        ),
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'app',
          hotReload: true,
        ),
      );
      expect(spec, same);
      expect(spec.hashCode, same.hashCode);
      expect(spec, isNot(Object()));
    });

    test('a different export list is unequal (length and element)', () {
      final shorter = ZfaLayerSpec.fromTrusted(
        publicExports: <String>['ZfaLayerSpec'],
        persistence: ZfaPersistenceDescriptor.sqlite(),
        capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
        links: ZfaLinkDescriptor.isolate,
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'bootstrap',
          singletonPolicy: ZfaSingletonPolicy.eager(),
          recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
        ),
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'app',
          hotReload: true,
        ),
      );
      final otherElement = ZfaLayerSpec.fromTrusted(
        publicExports: <String>['ZfaLayerSpec', 'RandomIdService'],
        persistence: ZfaPersistenceDescriptor.sqlite(),
        capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
        links: ZfaLinkDescriptor.isolate,
        diContract: ZfaDiBootstrapDescriptor.fromTrusted(
          entrypoint: 'bootstrap',
          singletonPolicy: ZfaSingletonPolicy.eager(),
          recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
        ),
        testingContract: ZfaTestingContract.fromTrusted(
          injectFakes: true,
          deterministicClock: true,
        ),
        flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
          mountPoint: 'app',
          hotReload: true,
        ),
      );
      expect(spec, isNot(shorter));
      expect(spec, isNot(otherElement));
    });

    test('each sub-descriptor field is compared', () {
      ZfaLayerSpec patched({
        ZfaPersistenceDescriptor? persistence,
        List<ZfaCapabilityDescriptor>? capabilities,
        ZfaLinkDescriptor? links,
        ZfaDiBootstrapDescriptor? diContract,
        ZfaTestingContract? testingContract,
        ZfaWidgetBridgeDescriptor? flutterBridge,
      }) => ZfaLayerSpec.fromTrusted(
        publicExports: spec.publicExports,
        persistence: persistence ?? spec.persistence,
        capabilities: capabilities ?? spec.capabilities,
        links: links ?? spec.links,
        diContract: diContract ?? spec.diContract,
        testingContract: testingContract ?? spec.testingContract,
        flutterBridge: flutterBridge ?? spec.flutterBridge,
      );

      expect(
        spec,
        isNot(
          patched(
            persistence: const ZfaPersistenceDescriptor.hiveCe(boxName: 'b'),
          ),
        ),
      );
      expect(
        spec,
        isNot(
          patched(
            capabilities: <ZfaCapabilityDescriptor>[
              ZfaCapabilityDescriptor.i18n,
            ],
          ),
        ),
      );
      expect(spec, isNot(patched(links: ZfaLinkDescriptor.socket)));
      expect(
        spec,
        isNot(
          patched(
            diContract: const ZfaDiBootstrapDescriptor.fromTrusted(
              entrypoint: 'other',
              singletonPolicy: ZfaSingletonPolicy.eager(),
              recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
            ),
          ),
        ),
      );
      expect(
        spec,
        isNot(
          patched(
            testingContract: const ZfaTestingContract.fromTrusted(
              injectFakes: false,
              deterministicClock: true,
            ),
          ),
        ),
      );
      expect(
        spec,
        isNot(
          patched(
            flutterBridge: const ZfaWidgetBridgeDescriptor.fromTrusted(
              mountPoint: 'other',
              hotReload: true,
            ),
          ),
        ),
      );
    });

    test('the capability list round-trips through a JSON wire', () {
      ZfaLayerSpec withCapabilities(List<ZfaCapabilityDescriptor> caps) =>
          ZfaLayerSpec.fromTrusted(
            publicExports: spec.publicExports,
            persistence: spec.persistence,
            capabilities: caps,
            links: spec.links,
            diContract: spec.diContract,
            testingContract: spec.testingContract,
            flutterBridge: spec.flutterBridge,
          );

      final multi = withCapabilities(<ZfaCapabilityDescriptor>[
        ZfaCapabilityDescriptor.clock,
        ZfaCapabilityDescriptor.scheduler,
        ZfaCapabilityDescriptor.keyValueStore,
      ]);
      final wire = multi.toWire();
      // Enums cross the wire as their names, in list order.
      expect(wire['capabilities'], <String>[
        'clock',
        'scheduler',
        'keyValueStore',
      ]);
      // A real transport hop: the wire map survives JSON and decodes back.
      final transported =
          jsonDecode(jsonEncode(multi.toJson())) as Map<String, dynamic>;
      final decoded = ZfaLayerSpec.fromWire(transported);
      expect(decoded.isOk, isTrue);
      expect(decoded.valueOrNull, multi);
      expect(decoded.valueOrNull!.capabilities, <ZfaCapabilityDescriptor>[
        ZfaCapabilityDescriptor.clock,
        ZfaCapabilityDescriptor.scheduler,
        ZfaCapabilityDescriptor.keyValueStore,
      ]);

      // The field is the ordered list form: order is part of the value, while
      // the members still compare as sets.
      final reordered = withCapabilities(<ZfaCapabilityDescriptor>[
        ZfaCapabilityDescriptor.keyValueStore,
        ZfaCapabilityDescriptor.clock,
        ZfaCapabilityDescriptor.scheduler,
      ]);
      expect(reordered, isNot(multi));
      expect(reordered.capabilities.toSet(), multi.capabilities.toSet());

      // The pointer lens reads and writes the field through copyWith.
      final capabilities = ZfaLayerSpec.resolvePath('/capabilities')!;
      expect(capabilities.get(multi), multi.capabilities);
      expect(
        capabilities.set(multi, <ZfaCapabilityDescriptor>[
          ZfaCapabilityDescriptor.idempotencyOwner,
        ]).capabilities,
        <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.idempotencyOwner],
      );
    });

    test('toString names the spec and carries the persistence leaf', () {
      expect(spec.toString(), contains('ZfaLayerSpec'));
      // The persistence target is a carrying leaf now, so the spec's
      // `toString` renders the leaf's own `toString` — type name and fields —
      // not an enum value name.
      expect(
        spec.toString(),
        contains(
          'persistence: SqlitePersistenceDescriptor('
          'tasksTable: zfa_tasks',
        ),
      );
    });
  });

  group('ZfaMisuseError', () {
    test('value equality, hashCode and toString reflect the fields', () {
      // Non-const instances: distinct objects with equal fields, so `identical`
      // is false and the field comparison (not the identity short-circuit) runs.
      final a = ZfaMisuseError(
        'resolve before bootstrap',
        fixHint: 'bootstrap',
      );
      final b = ZfaMisuseError(
        'resolve before bootstrap',
        fixHint: 'bootstrap',
      );
      final other = ZfaMisuseError(
        'resolve before bootstrap',
        fixHint: 'call run first',
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      // Pins the field order: a swapped-argument hash would differ.
      expect(a.hashCode, Object.hash('resolve before bootstrap', 'bootstrap'));
      expect(a.message, 'resolve before bootstrap');
      expect(a.fixHint, 'bootstrap');
      expect(a, isNot(other));
      expect(a, isNot(Object()));
      expect(
        a,
        isNot(ZfaMisuseError('duplicate registration', fixHint: 'bootstrap')),
      );
      expect(a.toString(), contains('resolve before bootstrap'));
      expect(a.toString(), contains('bootstrap'));
    });

    test('is a throwable Exception (so emitted hosts can throw it)', () {
      const error = ZfaMisuseError('x', fixHint: 'y');
      expect(error, isA<Exception>());
      expect(
        () => throw error,
        throwsA(isA<ZfaMisuseError>().having((e) => e.fixHint, 'fixHint', 'y')),
      );
    });
  });
}
