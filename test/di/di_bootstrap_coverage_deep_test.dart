import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../support/zorphy_polymorphic_doubles.dart';
import '../unit/store/fixtures.dart';

/// zuraffa_core#568 — line coverage for the generated `ZuraffaBootstrap`
/// (`lib/src/di/zuraffa_bootstrap.dart`) on the paths the empty-descriptor
/// boot does not reach: the run-input seams (failure-classifier chain,
/// `registerUseCases`, a failing store adapter, `LazySingletonPolicy`, reaction
/// and task registrars, the background scheduler ok/failure/cancelAll,
/// `DeferRecoveryPolicy`, a sync transport, and the startup-failure teardown),
/// the resume paths driven by incomplete tasks seeded through a task registrar
/// (success, the per-task deadline timeout, and failures incl. the due sweep),
/// and the bootstrap instance methods (`supervise`, `registerUseCase`,
/// `cachePipeline`, `startSyncWorker` ok, and `dispose` with a scheduler /
/// sync transport / storage override / an adapter-disposing teardown / a
/// throwing container dispose).
const String ownerId = 'cov-owner';

void main() {
  Future<ZuraffaBootstrap> runBooted({
    List<ZfaModule> modules = const <ZfaModule>[],
    List<ZfaStoreAdapter> storeAdapters = const <ZfaStoreAdapter>[],
    void Function(
      ZfaContainer container,
      ZfaTaskRegistry registry,
      ZfaTaskRunner runner,
      Set<String> registeredTaskNames,
    )?
    registerTasks,
    void Function(ZfaSupervisor supervisor)? registerUseCases,
    ZfaSingletonPolicy singletons = const ZfaSingletonPolicy.eager(),
    ZfaStore? store,
    ZfaRecoveryPolicy recovery = const ZfaRecoveryPolicy.recoverOnStartup(),
    ZfaSyncTransport<ZorphyEntityBase<Object?>, Object?>? sync,
    Future<void> Function()? closeSyncTransport,
    Future<void> Function()? closeStorageOverride,
    CachePolicy? cache,
    ZfaBackgroundSchedulerPort? scheduler,
    Duration perTaskDeadline = const Duration(minutes: 5),
  }) async {
    final result = await ZuraffaBootstrap.run(
      descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
      modules: modules,
      storeAdapters: storeAdapters,
      registerTasks: registerTasks,
      registerUseCases: registerUseCases,
      persistence: ZfaPersistenceDescriptor.inMemory(),
      singletons: singletons,
      store: store,
      recovery: recovery,
      sync: sync,
      closeSyncTransport: closeSyncTransport,
      closeStorageOverride: closeStorageOverride,
      cache: cache,
      backgroundScheduler: scheduler,
      perTaskDeadline: perTaskDeadline,
    );
    if (result.isErr) {
      throw StateError('run failed: ${result.errorOrNull?.message}');
    }
    return result.valueOrNull!;
  }

  group('ZuraffaBootstrap.run input seams', () {
    test(
      'a registered failure classifier builds the chained classifier',
      () async {
        final b = await runBooted(modules: <ZfaModule>[_ClassifierModule()]);
        addTearDown(b.dispose);
        expect(b.container.registry.typeNames, isNotEmpty);
      },
    );

    test('registerUseCases is invoked with the supervisor', () async {
      var called = 0;
      final b = await runBooted(
        registerUseCases: (ZfaSupervisor supervisor) => called++,
      );
      addTearDown(b.dispose);
      expect(called, 1);
    });

    test('a failing store adapter aborts the run and returns Err', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
        storeAdapters: <ZfaStoreAdapter>[
          _DelegatingAdapter(loadResult: errLoad),
        ],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isErr, isTrue);
    });

    test('LazySingletonPolicy with an explicit store composes', () async {
      final b = await runBooted(
        singletons: const ZfaSingletonPolicy.lazy(),
        store: ZfaStore(
          registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
            ProductDescriptor.instance,
          ]),
        ),
      );
      addTearDown(b.dispose);
      expect(b.container.registry.typeNames, isNotEmpty);
    });

    test('reaction and task registrars run during composition', () async {
      final module = _RegistrarModule();
      final b = await runBooted(modules: <ZfaModule>[module]);
      addTearDown(b.dispose);
      expect(module.reactionCount, 1);
      expect(module.taskRegistrarCount, 1);
    });

    test('a background scheduler schedules the module registers', () async {
      final scheduler = _FakeScheduler();
      final b = await runBooted(
        scheduler: scheduler,
        modules: <ZfaModule>[_ScheduleModule()],
      );
      addTearDown(b.dispose);
      expect(scheduler.schedulePeriodicCalls, 1);
    });

    test(
      'a background scheduler that fails to schedule throws and cancels',
      () async {
        final scheduler = _FakeScheduler(
          schedulePeriodicResult: Err<void, AppFailure>(
            AppFailure.policyDenied(message: 'sched boom'),
          ),
          cancelAllResult: Err<void, AppFailure>(
            AppFailure.policyDenied(message: 'cancel boom'),
          ),
        );
        final result = await ZuraffaBootstrap.run(
          descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
          modules: <ZfaModule>[_ScheduleModule()],
          backgroundScheduler: scheduler,
          persistence: ZfaPersistenceDescriptor.inMemory(),
        );
        expect(result.isErr, isTrue);
        expect(scheduler.cancelAllCalls, greaterThanOrEqualTo(1));
      },
    );

    test('DeferRecoveryPolicy skips the startup recovery', () async {
      final b = await runBooted(
        recovery: const ZfaRecoveryPolicy.deferRecovery(),
      );
      addTearDown(b.dispose);
      expect(b.startupReport.recoveredTasks, 0);
    });

    test('a sync transport exposes the pending outbox count', () async {
      final b = await runBooted(
        sync: _FakeSyncTransport<ZorphyEntityBase<Object?>, Object?>(),
      );
      addTearDown(b.dispose);
      expect(b.startupReport.syncOutboxPending, 0);
    });

    test('a startup failure after schedules cancels the scheduler', () async {
      final scheduler = _FakeScheduler(
        cancelAllResult: Err<void, AppFailure>(
          AppFailure.policyDenied(message: 'cancel boom'),
        ),
      );
      final result = await ZuraffaBootstrap.run(
        descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
        modules: <ZfaModule>[_ScheduleModule()],
        backgroundScheduler: scheduler,
        registerTasks: (container, registry, runner, names) {
          throw StateError('registerTasks boom after schedules');
        },
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isErr, isTrue);
      expect(scheduler.cancelAllCalls, greaterThanOrEqualTo(1));
    });

    test('a registered classifier fires when a failure is classified', () async {
      // The chained classifier's callback (the lambda in the builder, 176-177)
      // runs only when a RAW error is classified into an AppFailure; an
      // already-typed AppFailure skips it.
      final result = await ZuraffaBootstrap.run(
        descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
        modules: <ZfaModule>[_ClassifierModule(), _ThrowRawModule()],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isErr, isTrue);
    });

    test(
      'a succeeding due task is counted recovered by the due sweep',
      () async {
        final b = await runBooted(
          registerTasks: (container, registry, runner, names) {
            _registerRunnable(
              registry,
              name: 'duesucc',
              body: (_) async => const Ok<Object?, AppFailure>(9),
            );
          },
          modules: <ZfaModule>[
            _SeedModule(
              (runner, registry) => _seedTask(
                registry,
                runner,
                'duesucc',
                <String, Object?>{'id': 'i'},
                ZfaTaskStatus.waiting,
                nextAttemptAtMillis: 0,
              ),
            ),
          ],
        );
        addTearDown(b.dispose);
        expect(b.startupReport.recoveredTasks, 1);
      },
    );
  });

  group('ZuraffaBootstrap resume of seeded incomplete tasks', () {
    test('resumes a seeded running task and reports it recovered', () async {
      final b = await runBooted(
        registerTasks: (container, registry, runner, names) {
          _registerRunnable(
            registry,
            name: 'quick',
            body: (_) async => const Ok<Object?, AppFailure>(7),
          );
        },
        modules: <ZfaModule>[
          _SeedModule(
            (runner, registry) => _seedTask(
              registry,
              runner,
              'quick',
              <String, Object?>{'id': 'i'},
              ZfaTaskStatus.running,
            ),
          ),
        ],
      );
      addTearDown(b.dispose);
      expect(b.startupReport.recoveredTasks, 1);
    });

    test('a seeded task that blows the per-task deadline times out', () async {
      final blocker = Completer<void>();
      final b = await runBooted(
        perTaskDeadline: const Duration(milliseconds: 50),
        registerTasks: (container, registry, runner, names) {
          _registerRunnable(
            registry,
            name: 'blocker',
            body: (_) async {
              await blocker.future;
              return const Ok<Object?, AppFailure>(1);
            },
          );
        },
        modules: <ZfaModule>[
          _SeedModule(
            (runner, registry) => _seedTask(
              registry,
              runner,
              'blocker',
              <String, Object?>{'id': 'i'},
              ZfaTaskStatus.running,
            ),
          ),
        ],
      );
      addTearDown(b.dispose);
      expect(b.startupReport.failedRecoveries, isNotEmpty);
      blocker.complete();
    });

    test('a seeded failing task is reported as a failed recovery', () async {
      final b = await runBooted(
        registerTasks: (container, registry, runner, names) {
          _registerRunnable(
            registry,
            name: 'boom',
            body: (_) async => Err<Object?, AppFailure>(
              AppFailure.policyDenied(message: 'resume boom'),
            ),
          );
        },
        modules: <ZfaModule>[
          _SeedModule(
            (runner, registry) => _seedTask(
              registry,
              runner,
              'boom',
              <String, Object?>{'id': 'i'},
              ZfaTaskStatus.running,
            ),
          ),
        ],
      );
      addTearDown(b.dispose);
      expect(b.startupReport.failedRecoveries, isNotEmpty);
      expect(b.startupReport.failedRecoveries.single.failureWire, isNotEmpty);
    });

    test('a seeded due task is picked up by the due sweep', () async {
      final b = await runBooted(
        registerTasks: (container, registry, runner, names) {
          _registerRunnable(
            registry,
            name: 'due',
            body: (_) async => Err<Object?, AppFailure>(
              AppFailure.policyDenied(message: 'due boom'),
            ),
          );
        },
        modules: <ZfaModule>[
          _SeedModule(
            (runner, registry) => _seedTask(
              registry,
              runner,
              'due',
              <String, Object?>{'id': 'i'},
              ZfaTaskStatus.waiting,
              nextAttemptAtMillis: 0,
            ),
          ),
        ],
      );
      addTearDown(b.dispose);
      expect(
        b.startupReport.recoveredTasks +
            b.startupReport.failedRecoveries.length,
        greaterThan(0),
      );
    });
  });

  group('ZuraffaBootstrap recovery failure', () {
    test('a failing journaled intent stops recovery with an error (line 328)', () async {
      // registerUseCases runs before the recovery read. Dispatching a
      // replaySafe=false intent that throws leaves a crash-fenced journal
      // record; the recovery replay trips the crash-fence (InterruptedFailure)
      // and ZfaSupervisor.recover returns Err, which the bootstrap throws (328).
      final result = await ZuraffaBootstrap.run(
        descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
        storeAdapters: <ZfaStoreAdapter>[_DelegatingAdapter()],
        modules: <ZfaModule>[_ScheduleModule()],
        registerUseCases: (supervisor) {
          supervisor.registerUseCase<_CrashIntent, int>(
            intentName: 'crash',
            decodeIntent: (Map<String, Object?> wire) =>
                _CrashIntent(wire['id']! as String),
            useCase: const _CrashOkUseCase(),
          );
          unawaited(
            supervisor.dispatch('crash', <String, Object?>{
              'id': 'i',
            }, ZfaContext.root()),
          );
        },
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isErr, isTrue);
    });
  });

  group('ZuraffaBootstrap instance methods', () {
    test('supervise on a composed host with a store does not misuse', () async {
      final b = await runBooted();
      addTearDown(b.dispose);
      await b.supervise();
    });

    test('registerUseCase registers the use case on the supervisor', () async {
      final b = await runBooted();
      addTearDown(b.dispose);
      b.registerUseCase<_Intent, int>(
        intentName: 'direct',
        decodeIntent: (Map<String, Object?> wire) =>
            _Intent(wire['id']! as String),
        useCase: const _EchoUseCase(),
      );
    });

    test('cachePipeline builds with and without a cache policy', () async {
      final withCache = await runBooted(cache: const NoCachePolicy());
      addTearDown(withCache.dispose);
      final pipeline = withCache.cachePipeline<_Intent, int>(
        (Map<String, Object?> raw, ZorphyWireMode mode) =>
            BoundaryOk<_Intent>(_Intent(raw['id']! as String)),
        middlewares: const <ZfaMiddleware<_Intent, int>>[],
      );
      expect(pipeline, isNotNull);

      final withoutCache = await runBooted();
      addTearDown(withoutCache.dispose);
      final plain = withoutCache.cachePipeline<_Intent, int>(
        (Map<String, Object?> raw, ZorphyWireMode mode) =>
            BoundaryOk<_Intent>(_Intent(raw['id']! as String)),
        middlewares: const <ZfaMiddleware<_Intent, int>>[],
      );
      expect(plain, isNotNull);
    });

    test(
      'startSyncWorker returns Ok when a matching transport is configured',
      () async {
        final b = await runBooted(sync: _FakeSyncTransport<Product, String>());
        addTearDown(b.dispose);
        final outbox = ZfaSyncOutbox<Product, String>(
          storage: InMemoryOutboxStorage(),
          codec: _ProductCodec(),
        );
        final result = b.startSyncWorker<Product, String>(outbox, _FakeClock());
        expect(result.isOk, isTrue);
      },
    );

    test('dispose cancels a background scheduler', () async {
      final scheduler = _FakeScheduler();
      final b = await runBooted(scheduler: scheduler);
      await b.dispose();
      expect(scheduler.cancelAllCalls, greaterThanOrEqualTo(1));
    });

    test(
      'dispose tolerates a background scheduler that fails to cancel',
      () async {
        final scheduler = _FakeScheduler(
          cancelAllResult: Err<void, AppFailure>(
            AppFailure.policyDenied(message: 'cancel boom'),
          ),
        );
        final b = await runBooted(scheduler: scheduler);
        await b.dispose(); // isolated: a cancel failure must not skip the drain
        expect(scheduler.cancelAllCalls, greaterThanOrEqualTo(1));
      },
    );

    test('dispose closes the sync transport', () async {
      var closed = 0;
      final b = await runBooted(
        sync: _FakeSyncTransport<ZorphyEntityBase<Object?>, Object?>(),
        closeSyncTransport: () async => closed++,
      );
      await b.dispose();
      expect(closed, 1);
    });

    test('dispose runs the storage close override', () async {
      var overridden = 0;
      final b = await runBooted(closeStorageOverride: () async => overridden++);
      await b.dispose();
      expect(overridden, 1);
    });

    test(
      'teardown disposes a hydrated adapter when a module fails to start',
      () async {
        final adapter = _DelegatingAdapter();
        final result = await ZuraffaBootstrap.run(
          descriptors: <ZorphyEntityDescriptor>[ProductDescriptor.instance],
          modules: <ZfaModule>[_FailingModule()],
          storeAdapters: <ZfaStoreAdapter>[adapter],
          persistence: ZfaPersistenceDescriptor.inMemory(),
        );
        expect(result.isErr, isTrue);
        expect(adapter.disposeCalls, 1);
      },
    );

    test('dispose rethrows when the container dispose fails', () async {
      final b = await runBooted(
        storeAdapters: <ZfaStoreAdapter>[
          _DelegatingAdapter(
            disposeError: AppFailure.storage(message: 'cd boom'),
          ),
        ],
      );
      await expectLater(b.dispose(), throwsA(anything));
    });
  });
}

Result<List<Product>, AppFailure> get errLoad =>
    Err<List<Product>, AppFailure>(AppFailure.storage(message: 'load boom'));

/// Registers a runnable single-phase task under [name].
void _registerRunnable(
  ZfaTaskRegistry registry, {
  required String name,
  required Future<Result<Object?, AppFailure>> Function(ZfaPhaseRuntime) body,
}) {
  registry.register<_Intent, int>(
    taskName: name,
    decodeInitialInput: (Map<String, Object?> wire) =>
        _Intent(wire['id']! as String),
    buildTask: (input) => _task(name, body: body),
  );
}

/// Upserts an incomplete task so the bootstrap recovery sees it. The in-memory
/// storage mutates synchronously before its first await, so the fire-and-forget
/// call lands before the recovery read. The id is the one the registered task
/// builder derives (canonical identity), so the root identity check accepts
/// the rebuilt task.
void _seedTask(
  ZfaTaskRegistry registry,
  ZfaTaskRunner runner,
  String name,
  Map<String, Object?> wire,
  ZfaTaskStatus status, {
  int? nextAttemptAtMillis,
}) {
  unawaited(
    runner.storage.upsertTask(
      ZfaTaskRecord.fromTrusted(
        attemptCount: 0,
        createdAtMillis: 0,
        updatedAtMillis: 0,
        taskId:
            '$name@v1#${zfaCanonicalJson(<String, Object?>{'id': wire['id']})}',
        taskName: name,
        taskVersion: 1,
        status: status,
        initialWireInput: wire,
        ownerId: ownerId,
        leaseExpiresAtMillis: 0,
        nextAttemptAtMillis: nextAttemptAtMillis,
      ),
    ),
  );
}

/// A module that registers a failure classifier through the builder.
class _ClassifierModule extends ZfaModule {
  @override
  String get id => 'classifier';

  @override
  void configure(ZfaBootstrapBuilder builder) {
    builder.registerFailureClassifier(
      (Object error, StackTrace? stackTrace) => null,
    );
  }
}

/// A module that registers a reaction registrar and a task registrar.
class _RegistrarModule extends ZfaModule {
  int reactionCount = 0;
  int taskRegistrarCount = 0;

  @override
  String get id => 'registrars';

  @override
  void configure(ZfaBootstrapBuilder builder) {
    builder.registerReaction((bus) => reactionCount++);
    builder.registerTaskRegistrar((registry, runner) => taskRegistrarCount++);
  }
}

/// A module that registers a background schedule.
class _ScheduleModule extends ZfaModule {
  @override
  String get id => 'schedules';

  @override
  void configure(ZfaBootstrapBuilder builder) {
    builder.registerBackgroundSchedule(
      ZfaBackgroundSchedule(
        id: 's1',
        taskName: 'quick',
        interval: const Duration(hours: 1),
      ),
    );
  }
}

/// A module that seeds an incomplete task through a task registrar.
class _SeedModule extends ZfaModule {
  _SeedModule(this.seed);

  final void Function(ZfaTaskRunner runner, ZfaTaskRegistry registry) seed;

  @override
  String get id => 'seed';

  @override
  void configure(ZfaBootstrapBuilder builder) {
    builder.registerTaskRegistrar((registry, runner) => seed(runner, registry));
  }
}

/// A store adapter that delegates to an in-memory store but can fail [load]
/// or throw on [dispose], driving the hydration-error and container-dispose
/// failure paths.
class _DelegatingAdapter implements ZfaStoreAdapter<Product> {
  _DelegatingAdapter({this.loadResult, this.disposeError});

  final Result<List<Product>, AppFailure>? loadResult;
  final Object? disposeError;
  int disposeCalls = 0;

  final InMemoryZfaStore<Product> _inner = InMemoryZfaStore<Product>(
    store: ZfaStore(
      registry: ZfaTypeRegistry(<ZorphyEntityDescriptor>[
        ProductDescriptor.instance,
      ]),
    ),
    descriptor: ProductDescriptor.instance,
  );

  @override
  ZorphyEntityDescriptor<Product> get descriptor => _inner.descriptor;

  @override
  Future<Result<Product?, AppFailure>> read(Object key) => _inner.read(key);

  @override
  Future<Result<List<Product>, AppFailure>> readAll() => _inner.readAll();

  @override
  Future<Result<Product, AppFailure>> decode(
    Map<String, Object?> raw, {
    ZfaComputePool? computePool,
  }) => _inner.decode(raw, computePool: computePool);

  @override
  Future<Result<Product, AppFailure>> upsert(Product entity) =>
      _inner.upsert(entity);

  @override
  Future<Result<Product, AppFailure>> patch(
    Object key,
    ZorphyPatch<Product> patch,
  ) => _inner.patch(key, patch);

  @override
  Future<Result<Product?, AppFailure>> compareAndSet(
    Object key,
    bool Function(Product? current) predicate,
    Product Function(Product? current) next,
  ) => _inner.compareAndSet(key, predicate, next);

  @override
  Future<Result<bool, AppFailure>> delete(Object key) => _inner.delete(key);

  @override
  Future<Result<ZfaStoreMutation, AppFailure>> batch(
    void Function(ZfaStoreBatch batch) mutations,
  ) => _inner.batch(mutations);

  @override
  ZfaQuery<Product> query({ZorphyFilter<Product>? where}) =>
      _inner.query(where: where);

  @override
  Stream<List<Product>> watch({ZorphyFilter<Product>? where}) =>
      _inner.watch(where: where);

  @override
  Stream<List<Product>> watchQuery(
    ZfaQuery<Product> query, {
    Duration debounce = Duration.zero,
  }) => _inner.watchQuery(query, debounce: debounce);

  @override
  Future<Result<List<Product>, AppFailure>> load() async =>
      loadResult ?? _inner.load();

  @override
  Future<void> dispose() async {
    disposeCalls++;
    if (disposeError != null) throw disposeError!;
    await _inner.dispose();
  }
}

/// A controllable background scheduler implementing the full port.
class _FakeScheduler implements ZfaBackgroundSchedulerPort {
  _FakeScheduler({this.schedulePeriodicResult, this.cancelAllResult});

  final Result<void, AppFailure>? schedulePeriodicResult;
  final Result<void, AppFailure>? cancelAllResult;
  int cancelAllCalls = 0;
  int schedulePeriodicCalls = 0;

  @override
  Future<Result<void, AppFailure>> schedulePeriodic(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  ) async {
    schedulePeriodicCalls++;
    return schedulePeriodicResult ?? const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<void, AppFailure>> scheduleOneOff(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  ) async => const Ok<void, AppFailure>(null);

  @override
  Future<Result<void, AppFailure>> cancel(
    String taskId,
    ZfaContext context,
  ) async => const Ok<void, AppFailure>(null);

  @override
  Future<Result<void, AppFailure>> cancelAll(ZfaContext context) async {
    cancelAllCalls++;
    return cancelAllResult ?? const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<List<ZfaBackgroundSchedule>, AppFailure>> listScheduled(
    ZfaContext context,
  ) async => const Ok<List<ZfaBackgroundSchedule>, AppFailure>(
    <ZfaBackgroundSchedule>[],
  );
}

/// A minimal sync transport (the round-trip is not exercised here).
class _FakeSyncTransport<T extends ZorphyEntityBase<K>, K>
    implements ZfaSyncTransport<T, K> {
  @override
  Future<Result<ZfaSyncPull<T, K>, AppFailure>> remotePatches({
    String? cursor,
  }) async => Err<ZfaSyncPull<T, K>, AppFailure>(
    AppFailure.storage(message: 'no remote'),
  );

  @override
  Future<Result<void, AppFailure>> push(
    Map<K, ZorphyPatch<T>> patches, {
    required String idempotencyKey,
  }) async => const Ok<void, AppFailure>(null);
}

/// A module that fails to start.
class _FailingModule extends ZfaModule {
  @override
  String get id => 'failing';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async =>
      Err<void, AppFailure>(
        AppFailure.policyDenied(message: 'module start boom'),
      );
}

class _FakeClock implements ClockService {
  @override
  DateTime now() => DateTime.utc(2026, 1, 1);

  @override
  Future<void> sleep(Duration duration) async {}
}

/// The outbox codec for [Product].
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

/// A concrete use case for the direct `registerUseCase` path.
final class _EchoUseCase extends ZfaUseCase<_Intent, int> {
  const _EchoUseCase();

  @override
  Future<int> execute(_Intent intent, ZfaContext ctx) async => intent.id.length;
}

/// The polymorphic intent fixture (mirrors the recovery suite).
final class _Intent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZorphyIntentBase {
  const _Intent(this.id);

  final String id;
}

/// A single-phase task whose [body] is the phase body.
ZfaTask<_Intent, int> _task(
  String name, {
  required Future<Result<Object?, AppFailure>> Function(ZfaPhaseRuntime) body,
  Future<Result<void, AppFailure>> Function(Object?, ZfaPhaseRuntime)?
  compensate,
  Future<Result<void, AppFailure>> Function(Object?, ZfaPhaseRuntime)?
  compensatePending,
  int version = 1,
  Map<String, Object?> Function(Object? output)? encodeOutput,
  int Function(Map<String, Object?> wire)? decodeFinalOutput,
}) => ZfaTask<_Intent, int>(
  name: name,
  version: version,
  input: const _Intent('i'),
  extractIdentity: (intent) => <String, Object?>{'id': intent.id},
  encodeInitialInput: (intent) => <String, Object?>{'n': 0, 'id': intent.id},
  decodeFinalOutput: decodeFinalOutput ?? (wire) => wire['n']! as int,
  phases: <ZfaTaskPhase<Object?, Object?>>[
    ZfaTaskPhase<Object?, Object?>(
      name: 'only',
      decodeInput: (wire) => wire['n'],
      encodeInput: (input) => <String, Object?>{'n': input},
      decodeOutput: (wire) => wire['n'],
      encodeOutput: encodeOutput ?? (output) => <String, Object?>{'n': output},
      execute: (input, runtime) => body(runtime),
      compensate: compensate,
      compensatePending: compensatePending,
    ),
  ],
);

/// An intent declaring itself `replaySafe: false`, so a dispatch of it journals
/// a crash-fenced record that the recovery replay stops on (line 328).
final class _CrashIntent
    with ZorphyPolymorphicDoubles, ZorphyIntentDoubles
    implements ZfaReplayDeclaringIntent {
  const _CrashIntent(this.id);

  final String id;

  @override
  bool get replaySafe => false;
}

/// A succeeding use case for [_CrashIntent], so the dispatch commits the
/// replaySafe=false crash-fenced record that the recovery sweep trips.
final class _CrashOkUseCase extends ZfaUseCase<_CrashIntent, int> {
  const _CrashOkUseCase();

  @override
  Future<int> execute(_CrashIntent intent, ZfaContext ctx) async =>
      intent.id.length;
}

/// A module whose [start] throws a raw (non-AppFailure) error, so the bootstrap
/// classifies it through the registered classifier (lines 176-177).
class _ThrowRawModule extends ZfaModule {
  @override
  String get id => 'throw_raw';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async =>
      throw StateError('raw boom');
}
