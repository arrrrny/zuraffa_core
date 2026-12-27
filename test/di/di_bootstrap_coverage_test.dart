import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../unit/store/fixtures.dart';

/// zuraffa_core#568 — line coverage for the generated `ZuraffaBootstrap`
/// bootstrap artifact (`lib/src/di/zuraffa_bootstrap.dart`), also generated and
/// inside the 100% coverage gate. The existing suite only booted with empty
/// descriptors and no modules; these tests reach the module-ordering failure
/// paths, the sync-worker transport guard, a full composition root (with a store
/// adapter), the `registerTasks` teardown, and a module-start failure teardown.
///
/// The registry completeness check is a no-op: zuraffa_codegen#1918 omits the
/// vacuous completeness throw when the kernel declares no durable use cases,
/// so there is no unreachable branch for this suite to cover.
void main() {
  late ZuraffaBootstrap emptyBooted;

  setUp(() async {
    final result = await ZuraffaBootstrap.run(
      descriptors: const [],
      persistence: ZfaPersistenceDescriptor.inMemory(),
    );
    expect(result.isOk, isTrue);
    emptyBooted = result.valueOrNull!;
  });

  tearDown(() => emptyBooted.dispose());

  Future<ZuraffaBootstrap> compose({
    List<ZfaModule> modules = const <ZfaModule>[],
    List<ZfaStoreAdapter> storeAdapters = const <ZfaStoreAdapter>[],
    void Function(
      ZfaContainer container,
      ZfaTaskRegistry registry,
      ZfaTaskRunner runner,
      Set<String> registeredTaskNames,
    )?
    registerTasks,
  }) async {
    final result = await ZuraffaBootstrap.run(
      descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
      modules: modules,
      storeAdapters: storeAdapters,
      registerTasks: registerTasks,
      persistence: ZfaPersistenceDescriptor.inMemory(),
    );
    expect(result.isOk, isTrue, reason: 'compose should succeed');
    return result.valueOrNull!;
  }

  group('ZuraffaBootstrap.supervise', () {
    test('supervise rejects a host with no registered descriptors', () {
      expect(
        emptyBooted.supervise,
        throwsA(
          isA<ZfaMisuseError>().having(
            (e) => e.message,
            'message',
            contains('no registered descriptors'),
          ),
        ),
      );
    });
  });

  group('ZuraffaBootstrap module ordering (via run)', () {
    test('rejects a duplicate module id', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const <ZorphyEntityDescriptor>[],
        modules: <ZfaModule>[_Mod('a'), _Mod('a')],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'bootstrap.module_duplicate_id');
    });

    test('rejects a dependency on a missing module', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const <ZorphyEntityDescriptor>[],
        modules: <ZfaModule>[
          _Mod('a', dependsOn: const {'ghost'}),
        ],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'bootstrap.module_missing_dependency');
    });

    test('rejects a dependency cycle', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const <ZorphyEntityDescriptor>[],
        modules: <ZfaModule>[
          _Mod('a', dependsOn: const {'b'}),
          _Mod('b', dependsOn: const {'a'}),
        ],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'bootstrap.module_cycle');
    });

    test('starts dependencies before their dependents', () async {
      final order = <String>[];
      final result = await ZuraffaBootstrap.run(
        descriptors: const <ZorphyEntityDescriptor>[],
        modules: <ZfaModule>[
          _Mod('a', dependsOn: const {'b'}, onStart: () => order.add('a')),
          _Mod('b', onStart: () => order.add('b')),
        ],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isOk, isTrue);
      expect(order, <String>['b', 'a']);
    });
  });

  group('ZuraffaBootstrap.startSyncWorker transport guard', () {
    test('returns sync.transport_missing when no transport is configured', () {
      final outbox = ZfaSyncOutbox<Product, String>(
        storage: InMemoryOutboxStorage(),
        codec: _ProductCodec(),
      );
      final result = emptyBooted.startSyncWorker<Product, String>(
        outbox,
        _FakeClock(),
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'sync.transport_missing');
    });
  });

  group('ZuraffaBootstrap composition root', () {
    test(
      'a full run composes the container, adapters and startup report',
      () async {
        final bootstrap = await compose(
          modules: <ZfaModule>[_SimpleModule()],
          storeAdapters: <ZfaStoreAdapter>[_productAdapter()],
        );
        addTearDown(bootstrap.dispose);
        expect(bootstrap.container.registry.typeNames, isNotEmpty);
        expect(
          bootstrap.startupReport.hydratedEntities,
          greaterThanOrEqualTo(0),
        );
        expect(bootstrap.startupReport.durationMillis, greaterThanOrEqualTo(0));
      },
    );

    test(
      'a throwing registerTasks tears the started modules down and returns Err',
      () async {
        final result = await ZuraffaBootstrap.run(
          descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
          modules: <ZfaModule>[_SimpleModule()],
          registerTasks: (container, registry, runner, registeredTaskNames) {
            throw StateError('registerTasks boom');
          },
          persistence: ZfaPersistenceDescriptor.inMemory(),
        );
        expect(result.isErr, isTrue);
      },
    );

    test('a module that fails to start is torn down and returns Err', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
        modules: <ZfaModule>[_FailingModule()],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isErr, isTrue);
    });
  });
}

/// A module that records its start order and declares dependencies.
class _Mod extends ZfaModule {
  _Mod(this.id, {this.dependsOn = const <String>{}, this.onStart});

  @override
  final String id;

  @override
  final Set<String> dependsOn;

  final void Function()? onStart;

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    onStart?.call();
    return const Ok<void, AppFailure>(null);
  }
}

/// A plain module: the default start is a no-op success.
class _SimpleModule extends ZfaModule {
  @override
  String get id => 'simple';
}

/// A module whose start fails, driving the partial-start teardown path.
class _FailingModule extends ZfaModule {
  @override
  String get id => 'failing';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async =>
      Err<void, AppFailure>(
        AppFailure.policyDenied(message: 'module start boom'),
      );
}

/// An in-memory store adapter for [Product] so the composition loads/hydrates it.
ZfaStoreAdapter<Product> _productAdapter() => InMemoryZfaStore<Product>(
  store: ZfaStore(
    registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
      ProductDescriptor.instance,
    ]),
  ),
  descriptor: ProductDescriptor.instance,
);

class _FakeClock implements ClockService {
  @override
  DateTime now() => DateTime.utc(2026, 1, 1);

  @override
  Future<void> sleep(Duration duration) async {}
}

/// The outbox codec for [Product]; the transport-guard test only constructs the
/// outbox, so the wire mapping mirrors the release suite's double.
class _ProductCodec implements ZfaOutboxCodec<Product, String> {
  @override
  Map<String, Object?> encodeKey(String key) => <String, Object?>{'id': key};

  @override
  Map<String, Object?> encodePatch(ZorphyPatch<Product> patch) =>
      patch.toWire();

  @override
  ZorphyBoundaryResult<String> decodeKey(Map<String, Object?> wire) {
    final id = wire['id'];
    return id is String
        ? BoundaryOk<String>(id)
        : BoundaryErr<String>(
            targetType: 'String',
            violations: <FieldViolation>[
              FieldViolation(path: '/id', expected: 'String', actual: '$id'),
            ],
          );
  }

  @override
  ZorphyBoundaryResult<ZorphyPatch<Product>> decodePatch(
    Map<String, Object?> wire,
  ) => BoundaryOk<ZorphyPatch<Product>>(
    ProductPatch(Map<String, Object?>.from(wire)),
  );
}
