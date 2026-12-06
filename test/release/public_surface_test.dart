import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart' as testing;
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

import '../unit/store/fixtures.dart';

/// The public surface is an allowlist (AGENTS.md rule 2). Adding an export is
/// a deliberate act that updates this test in the same PR. This pins the
/// ZFC-002 failure/result surface.
void main() {
  test('AppFailure variants are all exported and sealed under AppFailure', () {
    final failures = <AppFailure>[
      AppFailure.network(message: 'n'),
      AppFailure.timeout(message: 't'),
      AppFailure.boundaryViolation(
        message: 'b',
        violations: const [
          FieldViolation(path: '/x', expected: 'int', actual: 'string'),
        ],
      ),
      AppFailure.cancelled(message: 'c'),
      AppFailure.interrupted(message: 'i'),
      AppFailure.conflict(message: 'cf'),
      AppFailure.notFound(message: 'nf'),
      AppFailure.policyDenied(message: 'pd'),
      AppFailure.storage(message: 's'),
      AppFailure.unexpected(message: 'u'),
    ];
    expect(failures, hasLength(10));
    for (final failure in failures) {
      expect(failure, isA<AppFailure>());
    }
  });

  test('Result, Ok, Err and AsyncSlice are exported', () {
    final Result<int, AppFailure> ok = Result<int, AppFailure>.ok(1);
    final Result<int, AppFailure> err = Result<int, AppFailure>.err(
      AppFailure.notFound(message: 'x'),
    );
    expect(ok, isA<Ok<int, AppFailure>>());
    expect(err, isA<Err<int, AppFailure>>());
    expect(ok.toAsyncSlice(), isA<AsyncSliceReady<int>>());
    expect(err.toAsyncSlice(), isA<AsyncSliceFailed<int>>());
  });

  test('ZFC-010 state surface is exported', () {
    final state = ZfaFeatureState<Product>(
      descriptor: ProductDescriptor.instance,
    );
    expect(state, isA<ZfaFeatureState<Product>>());
    expect(PatchDraft<Product>(), isA<PatchDraft<Product>>());
    expect(AsyncSlice<int>.idle(), isA<AsyncSlice<int>>());
    expect(
      AsyncSlice<int>.ready(data: 1, isRefreshing: false),
      isA<AsyncSliceReady<int>>(),
    );
  });

  test('ZFC-003 context surface is exported', () {
    final context = ZfaContext.root();
    expect(context, isA<ZfaContext>());
    expect(context.cancellation, isA<CancellationToken>());
    expect(context.budget, isA<CostBudget>());
    expect(context.child(), isA<ZfaContext>());
  });

  test('ZFC-004 signals surface is exported', () {
    final owner = Object();
    final signal = ZfaSignal<int>(owner, 1);
    final computed = ZfaComputed<int>(owner, () => signal.value + 1);
    expect(signal, isA<ZfaSignal<int>>());
    expect(computed, isA<ZfaComputed<int>>());
    expect(computed.value, 2);
    final effect = ZfaEffect(owner, () => computed.value);
    expect(effect, isA<ZfaEffect>());
    expect(zfaBatch, isA<void Function(void Function())>());
  });

  test('ZFC-006 use case surface is exported', () {
    final async_ = _TestUseCase();
    final sync = _TestSyncUseCase();
    final stream = _TestStreamUseCase();
    final background = _TestBackgroundUseCase();
    expect(async_, isA<ZfaUseCase<_TestIntent, int>>());
    expect(sync, isA<ZfaSyncUseCase<_TestIntent, int>>());
    expect(stream, isA<ZfaStreamUseCase<_TestIntent, int>>());
    expect(background, isA<ZfaBackgroundUseCase<_TestIntent, int>>());
  });

  test('ZFC-015 controller surface is exported', () {
    final controller = ZfaDefaultController<Product, _ProductUseCase>(
      descriptor: ProductDescriptor.instance,
      useCase: const _ProductUseCase(),
      owner: Object(),
    );
    expect(controller, isA<ZfaDefaultController<Product, _ProductUseCase>>());
    expect(controller.featureState, isA<ZfaFeatureState<Product>>());
    expect(controller.status, isA<ZfaSignal<AsyncSlice<Product>>>());
  });

  test('ZFC-021 presentation-tier contract surface is exported', () {
    const presenter = _CountPresenter();
    final state = ZfaFeatureState<Product>(
      descriptor: ProductDescriptor.instance,
    );
    expect(presenter.present(state), 0);
    final ZfaController<ZfaFeatureState<Product>, ZorphyIntentBase, Product>
    controller = ZfaDefaultController<Product, _ProductUseCase>(
      descriptor: ProductDescriptor.instance,
      useCase: const _ProductUseCase(),
      owner: Object(),
    );
    expect(controller.state, isA<ZfaSignal<ZfaFeatureState<Product>>>());
  });

  test('ZFC-007 middleware surface is exported', () {
    final policy = PolicyMiddleware<_TestIntent, int>(decide: (_, _) => null);
    final retry = RetryMiddleware<_TestIntent, int>();
    final telemetry = const TelemetryMiddleware<_TestIntent, int>();
    final dedupe = DedupeMiddleware<_TestIntent, int>();
    expect(policy, isA<ZfaMiddleware<_TestIntent, int>>());
    expect(retry, isA<ZfaMiddleware<_TestIntent, int>>());
    expect(telemetry, isA<ZfaMiddleware<_TestIntent, int>>());
    expect(dedupe, isA<ZfaMiddleware<_TestIntent, int>>());
    expect(intentDigest(const _TestIntent()), isA<String>());
  });

  test('ZFC-009 cache surface is exported', () {
    final policy = CachePolicy.cacheFirst(ttl: const Duration(seconds: 1));
    final middleware = ZfaStoreCacheMiddleware<CachePolicy, int>(
      policy: policy,
      decode: (raw, mode) => CachePolicy.fromWire(raw, mode: mode),
    );
    expect(policy, isA<CachePolicy>());
    expect(middleware, isA<ZfaMiddleware<CachePolicy, int>>());
    expect(middleware.mode, ZorphyWireMode.tolerant);
    expect(
      middleware.decodeIngress(CachePolicy.noCache().toWire()),
      isA<Ok<CachePolicy, AppFailure>>(),
    );
  });

  test('ZFC-008 store surface is exported', () {
    final registry = ZfaTypeRegistry();
    final store = ZfaStore(registry: registry);
    expect(registry, isA<ZfaTypeRegistry>());
    expect(store, isA<ZfaStore>());
    expect(store.registry, same(registry));
    expect(
      store.query<Product>(ProductDescriptor.instance),
      isA<ZfaQuery<Product>>(),
    );
    expect(
      store.document<Product>(ProductDescriptor.instance, 'p1'),
      isA<ZfaDocument<Product>>(),
    );
  });

  test('ZFC-013 sync outbox surface is exported', () {
    final outbox = ZfaSyncOutbox<Product, String>();
    expect(outbox, isA<ZfaSyncOutbox<Product, String>>());
    expect(outbox.isEmpty, isTrue);
    final merged = zfaMergeThreeWay<Product>(
      local: const ProductPatch(<String, Object?>{'name': 'B'}),
      remote: const ProductPatch(<String, Object?>{'price': 9.0}),
    );
    expect(merged, isA<Ok<ZorphyPatch<Product>, AppFailure>>());
  });

  test('ZFC-013 conflict strategy + compaction surface is exported', () {
    const strategies = <ZfaConflictStrategy<Product>>[
      ZfaServerWins<Product>(),
      ZfaClientWins<Product>(),
      ZfaLastWriteWins<Product>(),
    ];
    final custom = ZfaCustomMerge<Product>(
      ({
        required ZorphyPatch<Product> local,
        required ZorphyPatch<Product> remote,
        required DateTime localTime,
        required DateTime remoteTime,
      }) => local.compose(remote),
    );
    expect(strategies, hasLength(3));
    expect(custom, isA<ZfaConflictStrategy<Product>>());
    expect(custom.merge, isA<ZfaConflictResolver<Product>>());

    final outbox = ZfaSyncOutbox<Product, String>();
    outbox.enqueue('p1', const ProductPatch(<String, Object?>{'name': 'A'}));
    expect(
      outbox.compactPendingPatches(),
      isA<Map<String, ZorphyPatch<Product>>>(),
    );
  });

  test('ZFC-012 store adapter surface is exported', () {
    final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
    ]);
    final store = ZfaStore(registry: registry);
    final inMemory = InMemoryZfaStore<Product>(
      store: store,
      descriptor: ProductDescriptor.instance,
    );
    final injecting = FaultInjectingStoreAdapter<Product>(inMemory);

    expect(inMemory, isA<ZfaStoreAdapter<Product>>());
    expect(injecting, isA<ZfaStoreAdapter<Product>>());
    expect(injecting.delegate, same(inMemory));
    expect(inMemory.store, same(store));
    expect(injecting.descriptor, same(ProductDescriptor.instance));
    expect(ZfaStoreOp.values, hasLength(6));

    injecting.inject(ZfaStoreOp.read, AppFailure.network(message: 'n'));
    expect(injecting.queuedFaults(ZfaStoreOp.read), 1);
  });

  test(
    'ZFC-012 decode seam is exported and decodes through the adapter',
    () async {
      final registry = ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]);
      final store = ZfaStore(registry: registry);
      final inMemory = InMemoryZfaStore<Product>(
        store: store,
        descriptor: ProductDescriptor.instance,
      );

      final decoded = await inMemory.decode(<String, Object?>{
        'id': 'p1',
        'name': 'Widget',
        'price': 9.99,
      });
      expect(decoded, isA<Ok<Product, AppFailure>>());
      expect(
        store.decode<Product>(ProductDescriptor.instance, <String, Object?>{
          'id': 'p2',
          'name': 'Gadget',
          'price': 1.0,
        }),
        isA<Ok<Product, AppFailure>>(),
      );
    },
  );

  test('ZFC-011 link surface is exported', () async {
    ZorphyPatch<Product> decode(Map<String, Object?> wire) =>
        ProductPatch(Map<String, Object?>.from(wire));
    final loopback = LoopbackZfaLink<Product>(decode);
    expect(loopback, isA<ZfaLink<Product>>());
    // IsolateZfaLink and SocketZfaLink are exported (type literals resolve).
    expect(IsolateZfaLink<Product>, isNotNull);
    expect(SocketZfaLink<Product>, isNotNull);

    final received = Completer<void>();
    loopback.patches.listen((_) => received.complete());
    await loopback.send(const ProductPatch(<String, Object?>{'name': 'x'}));
    await received.future;
    await loopback.close();
  });

  test('ZFC-016 proof surface is exported', () async {
    final clock = ZfaVirtualClock(1);
    expect(clock.now, clock.epoch);
    expect(clock.advance(const Duration(seconds: 1)), isNot(clock.epoch));

    final detector = ZfaSignalLeakDetector()..watch(Object());
    final leakReport = await detector.verify(() async {});
    expect(leakReport.watchedCount, 1);
    expect(detector.watchedCount, 1);

    final harness = ZfaProofHarness(mutants: const <ZfaSeededMutant>[]).run();
    expect(harness.mutants, isEmpty);
    expect(harness.certified, isFalse);

    final suiteReport = ZfaProofSuite(
      flows: <ZfaProofFlow>[const ZfaWireBoundaryProof().flow()],
    ).certifyAll();
    expect(suiteReport.flows, <String>['wire-boundary']);
    expect(suiteReport.certified, isTrue);

    const gate = ZfaWorldDifferentialGate();
    final diff = gate.run(const <ZfaDifferentialBehavior>[]);
    expect(diff.verdict, ZfaDiffVerdict.pass);
    expect(diff.provesBehaviors, isFalse);

    final fuzz = ZfaBoundaryFuzzRunner<Product>(
      descriptor: ProductDescriptor.instance,
      corpus: <Map<String, Object?>>[
        <String, Object?>{'id': 'p1', 'name': 'Widget', 'price': 1.0},
      ],
    ).run();
    expect(fuzz.passed, isTrue);
    expect(fuzz.rows, isNotEmpty);

    expect(ZfaMutantVariant.values, hasLength(2));
    expect(ZfaDiffClass.values, hasLength(3));
  });

  test('ZFC-019 plugin contract surface is exported and version-pinned', () {
    const contract = ZfaPluginContract();
    expect(contract, isA<ZfaPluginContract>());
    expect(ZfaPluginContract.pluginApiVersion, 1);
    expect(contract.toWire()['pluginApiVersion'], 1);
  });

  test('#74 ZfaRoute architectural decorator is exported (L1 owns it)', () {
    // Layer 1 owns architectural decorators; @ZfaRoute is the only one that
    // ships now, with the RoutePlugin emitter that consumes it (L2-005).
    const route = ZfaRoute('/products');
    expect(route, isA<ZfaRoute>());
    expect(route.path, '/products');
    // The L0 data decorators stay in zorphy_annotation; L1 ships no @ZfaEntity.
    expect(ZfaRoute, isNotNull);
  });

  test(
    'ZFC-020 Layer 3 self-host descriptor + service vocabulary is exported',
    () {
      const spec = ZfaLayerSpec(
        publicExports: <String>['ZfaLayerSpec'],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        capabilities: ZfaCapabilityDescriptor.clock,
        links: ZfaLinkDescriptor.inProcess,
        diContract: ZfaDiBootstrapDescriptor(entrypoint: 'bootstrap'),
        testingContract: ZfaTestingContract(),
        flutterBridge: ZfaWidgetBridgeDescriptor(mountPoint: 'app'),
      );
      expect(spec, isA<ZfaLayerSpec>());
      expect(spec.persistence, isA<InMemoryPersistenceDescriptor>());
      expect(spec.capabilities, ZfaCapabilityDescriptor.clock);
      expect(spec.links, ZfaLinkDescriptor.inProcess);
      // ZfaPersistenceDescriptor is a sealed Zorphy union (#76 row 6), not an
      // enum: the four targets are its leaves, not `.values`.
      expect(
        <ZfaPersistenceDescriptor>[
          const ZfaPersistenceDescriptor.inMemory(),
          const ZfaPersistenceDescriptor.hiveCe(boxName: 'b'),
          ZfaPersistenceDescriptor.sqlite(),
          ZfaPersistenceDescriptor.fileWal(directoryPath: '/w'),
        ].map((d) => d.runtimeType).toSet(),
        hasLength(4),
      );
      expect(ZfaCapabilityDescriptor.values, hasLength(5));
      expect(ZfaLinkDescriptor.values, hasLength(3));
      // Service contracts are interfaces; the type literals resolve.
      expect(ClockService, isNotNull);
      expect(RandomIdService, isNotNull);
      expect(CryptoHashService, isNotNull);
      expect(I18nService, isNotNull);
      expect(SessionService, isNotNull);
      // The typed misuse diagnostic the DI/bootstrap factory emits (#106).
      const misuse = ZfaMisuseError('m', fixHint: 'f');
      expect(misuse, isA<Exception>());
      expect(misuse.fixHint, 'f');
    },
  );

  test('ZFC-014 WAL journal + supervisor surface is exported', () {
    final journal = ZfaWalJournal();
    final supervisor = ZfaSupervisor(
      handler: (intent, _) async => Result<Object?, AppFailure>.ok(intent),
      journal: journal,
    );
    final record = journal.append(const _TestIntent());
    expect(journal, isA<ZfaWalJournal>());
    expect(supervisor, isA<ZfaSupervisor>());
    expect(supervisor.journal, same(journal));
    expect(record, isA<ZfaWalRecord>());
    expect(record.status, ZfaWalStatus.pending);
    expect(
      journal.commit(record.sequence),
      isA<Ok<ZfaWalRecord, AppFailure>>(),
    );
  });

  test(
    'the testing barrel exports the conformance suites and stays isolated',
    () {
      // `lib/testing.dart` is a deliberate second entrypoint (action plan 6):
      // it must be importable on its own, carry the shared storage conformance
      // suites, and never be re-exported by the runtime barrel.
      expect(testing.ZfaConformanceHarness, isNotNull);
      expect(testing.runIdempotencyStorageConformanceSuite, isNotNull);
      expect(testing.runJournalStorageConformanceSuite, isNotNull);
      expect(testing.runOutboxStorageConformanceSuite, isNotNull);

      final runtimeBarrel = File('lib/zuraffa_core.dart').readAsStringSync();
      expect(
        runtimeBarrel.contains('testing'),
        isFalse,
        reason:
            'the runtime barrel must not re-export the testing library: a '
            'test-support surface is opt-in and never rides the runtime import',
      );
      final testingBarrel = File('lib/testing.dart').readAsStringSync();
      expect(
        testingBarrel.contains("export 'zuraffa_core.dart'"),
        isFalse,
        reason: 'the testing barrel must not pull the whole runtime back in',
      );
    },
  );
}

final class _TestIntent implements ZorphyIntentBase {
  const _TestIntent();
}

final class _ProductUseCase extends ZfaUseCase<_TestIntent, Product> {
  const _ProductUseCase();

  @override
  Future<Product> execute(_TestIntent intent, ZfaContext ctx) async =>
      const Product(id: 'p1', name: 'Widget', price: 9.99);
}

final class _CountPresenter
    implements ZfaPresenter<ZfaFeatureState<Product>, int> {
  const _CountPresenter();

  @override
  int present(ZfaFeatureState<Product> state) => state.length;
}

final class _TestUseCase extends ZfaUseCase<_TestIntent, int> {
  _TestUseCase();

  @override
  Future<int> execute(_TestIntent intent, ZfaContext ctx) async => 0;
}

final class _TestSyncUseCase extends ZfaSyncUseCase<_TestIntent, int> {
  _TestSyncUseCase();

  @override
  int execute(_TestIntent intent, ZfaContext ctx) => 0;
}

final class _TestStreamUseCase extends ZfaStreamUseCase<_TestIntent, int> {
  _TestStreamUseCase();

  @override
  Stream<int> execute(_TestIntent intent, ZfaContext ctx) =>
      Stream<int>.empty();
}

final class _TestBackgroundUseCase
    extends ZfaBackgroundUseCase<_TestIntent, int> {
  _TestBackgroundUseCase();

  @override
  Future<int> execute(_TestIntent intent, ZfaContext ctx) async => 0;
}
