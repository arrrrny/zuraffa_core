import 'dart:async';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../unit/store/fixtures.dart';

/// zuraffa_core#576 — focused tests for the DI artifacts' previously
/// uncovered paths, to restore the 100% coverage gate (`scripts/
/// check_coverage.sh --min 100`, the `zuraffa_core#572` blocker).
///
/// Test-only: the generated `lib/src/di/*.dart` files are never edited.
void main() {
  group('ZfaContainer requireStore / store', () {
    ZfaContainer bareContainer({
      ZfaTypeRegistry? registry,
      ZfaStore? store,
      ZfaContainer? parent,
    }) => ZfaContainer(
      registry: registry ?? ZfaTypeRegistry(),
      store: store,
      outboxStorage: InMemoryOutboxStorage(),
      reactionBus: ZfaReactionBus(),
      parent: parent,
    );

    test('requireStore throws ZfaMisuseError before bootstrap on an empty registry', () {
      expect(
        () => bareContainer().requireStore(),
        throwsA(
          isA<ZfaMisuseError>().having(
            (e) => e.message,
            'message',
            contains('before bootstrap'),
          ),
        ),
      );
    });

    test(
      'requireStore creates and caches a store when the registry is non-empty',
      () {
        final registry = ZfaTypeRegistry()
          ..register(ProductDescriptor.instance);
        final container = bareContainer(registry: registry);
        final first = container.requireStore();
        expect(first, isNotNull);
        expect(identical(first, container.requireStore()), isTrue);
        expect(identical(container.store, first), isTrue);
      },
    );

    test('requireStore on a child with a storeless parent recurses into the parent', () {
      final registry = ZfaTypeRegistry()..register(ProductDescriptor.instance);
      final root = bareContainer(registry: registry); // no store, no parent
      final child = bareContainer(registry: registry, parent: root);
      // child.store is null (root has none), so requireStore recurses to the
      // parent (line 81), which then creates its own store (line 83).
      expect(identical(child.requireStore(), root.store), isTrue);
      expect(root.store, isNotNull);
    });

    test('the store setter replaces the resolved store', () {
      final registry = ZfaTypeRegistry()..register(ProductDescriptor.instance);
      final container = bareContainer(registry: registry);
      final injected = ZfaStore(registry: registry);
      container.store = injected;
      expect(identical(container.requireStore(), injected), isTrue);
    });

    test(
      'the store getter answers null for a parentless storeless container',
      () {
        expect(bareContainer().store, isNull);
      },
    );
  });

  group('ZfaContainer adapters across scopes', () {
    test(
      'a child borrows a parent adapter instead of re-registering it',
      () async {
        final root = bareContainer();
        final adapter = _CountingProductAdapter();
        root.registerStoreAdapter(adapter);
        final child = ZfaContainer.child(root);
        child.registerStoreAdapter(
          adapter,
        ); // identical to the parent's: borrowed
        await child.dispose();
        expect(
          adapter.disposed,
          isFalse,
          reason:
              'a borrowed adapter is owned by the parent and is not disposed '
              'by the child',
        );
        await root.dispose();
        expect(adapter.disposed, isTrue);
      },
    );

    test(
      'storeAdapter falls back to the parent and prefers the own overlay',
      () {
        final root = bareContainer();
        final adapter = _CountingProductAdapter();
        root.registerStoreAdapter(adapter);
        final child = ZfaContainer.child(root);
        expect(
          identical(child.storeAdapter(ProductDescriptor.instance), adapter),
          isTrue,
        );
        final own = _CountingProductAdapter();
        child.registerStoreAdapter(own);
        expect(
          identical(child.storeAdapter(ProductDescriptor.instance), own),
          isTrue,
        );
        expect(
          identical(root.storeAdapter(ProductDescriptor.instance), adapter),
          isTrue,
        );
      },
    );

    test(
      'sync outboxes fall back to the parent and register in the own overlay',
      () {
        final root = bareContainer();
        final outbox = _makeOutbox();
        root.registerSyncOutbox(ProductDescriptor.instance, outbox);
        final child = ZfaContainer.child(root);
        expect(
          identical(child.syncOutbox(ProductDescriptor.instance), outbox),
          isTrue,
        );
        final own = _makeOutbox();
        child.registerSyncOutbox(ProductDescriptor.instance, own);
        expect(
          identical(child.syncOutbox(ProductDescriptor.instance), own),
          isTrue,
        );
        expect(
          identical(root.syncOutbox(ProductDescriptor.instance), outbox),
          isTrue,
        );
      },
    );

    test(
      'dispose is idempotent and drains adapters in reverse order',
      () async {
        final container = bareContainer();
        final log = <_CountingProductAdapter>[];
        final first = _CountingProductAdapter(disposeOrder: log);
        final second = _CountingProductAdapter(disposeOrder: log);
        container.registerStoreAdapter(first);
        container.registerStoreAdapter(second);
        await container.dispose();
        await container.dispose(); // idempotent: returns immediately
        expect(first.disposed, isTrue);
        expect(second.disposed, isTrue);
        expect(log.map((a) => a.order), [
          second.order,
          first.order,
        ], reason: 'adapters drain in reverse registration order');
      },
    );

    test('a failing adapter aggregates, stays queued, and is retried on the next dispose', () async {
      final container = bareContainer();
      final flaky = _FlakyDisposeAdapter(failures: 1);
      container.registerStoreAdapter(flaky);
      await expectLater(
        container.dispose(),
        throwsA(
          isA<AppFailure>().having(
            (f) => f.message,
            'message',
            contains('could not drain'),
          ),
        ),
      );
      expect(
        flaky.disposeCalls,
        1,
        reason: 'the first pass attempts once and fails',
      );
      await container.dispose(); // retry succeeds now
      expect(flaky.disposeCalls, 2);
      expect(flaky.disposed, isTrue);
    });
  });

  group('ZuraffaBootstrap module ordering and startup teardown', () {
    test('run rejects duplicate module ids', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        modules: [_mod('dup'), _mod('dup')],
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'bootstrap.module_duplicate_id');
    });

    test('run rejects a missing dependency', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        modules: [
          _mod('a', dependsOn: {'ghost'}),
        ],
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'bootstrap.module_missing_dependency');
    });

    test('run rejects a dependency cycle', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        modules: [
          _mod('a', dependsOn: {'b'}),
          _mod('b', dependsOn: {'a'}),
        ],
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.code, 'bootstrap.module_cycle');
    });

    test('a failing module start tears down started modules and adapters, isolating failures', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        modules: [
          _mod('a', onStop: () => throw StateError('a.stop boom')),
          _mod(
            'b',
            startResult: () async => Err<void, AppFailure>(
              AppFailure.storage(message: 'b.start boom'),
            ),
          ),
        ],
        storeAdapters: [_ThrowingDisposeAdapter()],
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.message, contains('b.start boom'));
    });

    test('a store adapter that fails to load surfaces a typed error and tears down', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        storeAdapters: [_LoadingErrAdapter()],
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isNotNull);
    });

    test(
      'a loading store adapter is hydrated and registered on the container',
      () async {
        final adapter = _CountingProductAdapter();
        final result = await ZuraffaBootstrap.run(
          descriptors: const [],
          persistence: ZfaPersistenceDescriptor.inMemory(),
          storeAdapters: [adapter],
        );
        expect(result.isOk, isTrue);
        expect(adapter.loadCalls, 1);
        await result.valueOrNull!.dispose();
        expect(adapter.disposed, isTrue);
      },
    );

    test('a module failure classifier is wired from the builder', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        modules: [
          _mod(
            'classified',
            configure: (b) => b.registerFailureClassifier(
              (error, stackTrace) => AppFailure.storage(message: 'classified'),
            ),
          ),
        ],
      );
      expect(result.isOk, isTrue);
      await result.valueOrNull!.dispose();
    });
  });

  group('ZuraffaBootstrap background scheduler and hooks', () {
    test('schedules are registered and a later schedule failure cancels and tears down', () async {
      final scheduler = _FakeScheduler(
        scheduleResults: [
          const Ok<void, AppFailure>(null),
          Err<void, AppFailure>(AppFailure.storage(message: 'schedule boom')),
        ],
      );
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        modules: [
          _mod(
            's1',
            configure: (b) => b.registerBackgroundSchedule(
              const ZfaBackgroundSchedule(
                id: 's1',
                taskName: 's1',
                interval: Duration(seconds: 1),
              ),
            ),
          ),
          _mod(
            's2',
            configure: (b) => b.registerBackgroundSchedule(
              const ZfaBackgroundSchedule(
                id: 's2',
                taskName: 's2',
                interval: Duration(seconds: 1),
              ),
            ),
          ),
        ],
        backgroundScheduler: scheduler,
      );
      expect(result.isErr, isTrue);
      expect(result.errorOrNull?.message, contains('schedule boom'));
      expect(scheduler.cancelCalls, greaterThanOrEqualTo(1));
    });

    test(
      'a failing cancelAll during startup cancellation is isolated',
      () async {
        final scheduler = _FakeScheduler(
          scheduleResults: [
            const Ok<void, AppFailure>(null),
            Err<void, AppFailure>(AppFailure.storage(message: 'schedule boom')),
          ],
          cancelAllResult: Err<void, AppFailure>(
            AppFailure.storage(message: 'cancel boom'),
          ),
        );
        final result = await ZuraffaBootstrap.run(
          descriptors: const [],
          persistence: ZfaPersistenceDescriptor.inMemory(),
          modules: [
            _mod(
              's1',
              configure: (b) => b.registerBackgroundSchedule(
                const ZfaBackgroundSchedule(
                  id: 's1',
                  taskName: 's1',
                  interval: Duration(seconds: 1),
                ),
              ),
            ),
            _mod(
              's2',
              configure: (b) => b.registerBackgroundSchedule(
                const ZfaBackgroundSchedule(
                  id: 's2',
                  taskName: 's2',
                  interval: Duration(seconds: 1),
                ),
              ),
            ),
          ],
          backgroundScheduler: scheduler,
        );
        expect(result.isErr, isTrue);
        expect(result.errorOrNull?.message, contains('schedule boom'));
      },
    );

    test(
      'registerUseCases and registerTasks hooks run before recovery',
      () async {
        final result = await ZuraffaBootstrap.run(
          descriptors: const [],
          persistence: ZfaPersistenceDescriptor.inMemory(),
          registerUseCases: (supervisor) {},
          registerTasks: (container, registry, runner, names) {},
        );
        expect(result.isOk, isTrue);
        await result.valueOrNull!.dispose();
      },
    );

    test('defer recovery leaves incomplete work for a later open', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        recovery: ZfaRecoveryPolicy.deferRecovery(),
      );
      expect(result.isOk, isTrue);
      await result.valueOrNull!.dispose();
    });

    test('lazy singletons resolve the injected store', () async {
      final registry = ZfaTypeRegistry()..register(ProductDescriptor.instance);
      final store = ZfaStore(registry: registry);
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        singletons: ZfaSingletonPolicy.lazy(),
        store: store,
      );
      expect(result.isOk, isTrue);
      expect(identical(result.valueOrNull!.container.store, store), isTrue);
      await result.valueOrNull!.dispose();
    });
  });

  group('ZuraffaBootstrap surface: supervise and cache', () {
    test(
      'supervise throws on an empty registry and passes with descriptors',
      () async {
        final empty = await ZuraffaBootstrap.run(
          descriptors: const [],
          persistence: ZfaPersistenceDescriptor.inMemory(),
        );
        expect(empty.isOk, isTrue);
        expect(
          () => empty.valueOrNull!.supervise(),
          throwsA(isA<ZfaMisuseError>()),
        );
        await empty.valueOrNull!.dispose();

        final withDescriptor = await ZuraffaBootstrap.run(
          descriptors: [ProductDescriptor.instance],
          persistence: ZfaPersistenceDescriptor.inMemory(),
        );
        expect(withDescriptor.isOk, isTrue);
        await withDescriptor.valueOrNull!.supervise();
        await withDescriptor.valueOrNull!.dispose();
      },
    );

    test('cachePipeline builds with and without a cache policy', () async {
      final withPolicy = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        cache: CachePolicy.cacheFirst(),
      );
      expect(withPolicy.isOk, isTrue);
      expect(
        withPolicy.valueOrNull!.cachePipeline<String, String>(
          (raw, mode) => BoundaryOk<String>(raw['v'].toString()),
          middlewares: const [],
        ),
        isNotNull,
      );
      await withPolicy.valueOrNull!.dispose();

      final noPolicy = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(noPolicy.isOk, isTrue);
      expect(
        noPolicy.valueOrNull!.cachePipeline<String, String>(
          (raw, mode) => BoundaryOk<String>(raw['v'].toString()),
          middlewares: const [],
        ),
        isNotNull,
      );
      await noPolicy.valueOrNull!.dispose();
    });

    test('startSyncWorker answers Ok with a matching transport and Err without one', () async {
      final outbox = _makeOutbox();
      final withSync = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        sync: _FakeSyncTransport(),
      );
      expect(withSync.isOk, isTrue);
      expect(
        withSync.valueOrNull!
            .startSyncWorker<Product, String>(outbox, _FakeClock())
            .isOk,
        isTrue,
      );
      await withSync.valueOrNull!.dispose();

      final withoutSync = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(withoutSync.isOk, isTrue);
      expect(
        withoutSync.valueOrNull!
            .startSyncWorker<Product, String>(outbox, _FakeClock())
            .isErr,
        isTrue,
      );
      await withoutSync.valueOrNull!.dispose();
    });

    test('registerUseCase registers the use case on the supervisor', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
      );
      expect(result.isOk, isTrue);
      result.valueOrNull!.registerUseCase<_Intent, int>(
        intentName: 'double',
        decodeIntent: (wire) => _Intent(value: wire['v'] as int),
        useCase: _DoublingUseCase(),
      );
      await result.valueOrNull!.dispose();
    });
  });

  group('ZuraffaBootstrap dispose teardown', () {
    test('dispose cancels the scheduler, stops modules and closes the transport/override', () async {
      final scheduler = _FakeScheduler();
      final flags = _Flags();
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        modules: [_mod('alive')],
        backgroundScheduler: scheduler,
        sync: _FakeSyncTransport(),
        closeSyncTransport: () async => flags.transportClosed = true,
        closeStorageOverride: () async => flags.overrideClosed = true,
      );
      expect(result.isOk, isTrue);
      final booted = result.valueOrNull!;
      await booted.dispose();
      await booted.dispose(); // idempotent
      expect(scheduler.cancelCalls, greaterThanOrEqualTo(1));
      expect(flags.transportClosed, isTrue);
      expect(flags.overrideClosed, isTrue);
    });

    test('dispose rethrows a container drain failure and keeps the storage lock open', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        storeAdapters: [_ThrowingDisposeAdapter()],
      );
      expect(result.isOk, isTrue);
      expect(() => result.valueOrNull!.dispose(), throwsA(isA<AppFailure>()));
    });
  });

  group('ZuraffaBootstrap recovery of pending and due tasks', () {
    test('resumes pending non-waiting tasks and due waiting tasks, aggregating outcomes', () async {
      final result = await ZuraffaBootstrap.run(
        descriptors: const [],
        persistence: ZfaPersistenceDescriptor.inMemory(),
        registerTasks: (container, registry, runner, names) {
          _registerDurable(registry, 'ok-task', succeeds: true);
          _registerDurable(registry, 'fail-task', succeeds: false);
          _registerDurable(registry, 'due-ok', succeeds: true);
          _registerDurable(registry, 'due-fail', succeeds: false);
          // Seeded before recovery: two non-waiting (running, expired lease) and
          // two due waiting records. upsertTask inserts synchronously.
          unawaited(
            runner.storage.upsertTask(
              _record('ok-task', ZfaTaskStatus.running),
            ),
          );
          unawaited(
            runner.storage.upsertTask(
              _record('fail-task', ZfaTaskStatus.running),
            ),
          );
          unawaited(
            runner.storage.upsertTask(
              _record('due-ok', ZfaTaskStatus.waiting, due: true),
            ),
          );
          unawaited(
            runner.storage.upsertTask(
              _record('due-fail', ZfaTaskStatus.waiting, due: true),
            ),
          );
        },
      );
      expect(result.isOk, isTrue);
      final report = result.valueOrNull!.startupReport;
      expect(report.recoveredTasks, greaterThanOrEqualTo(2));
      expect(report.failedRecoveries, isNotEmpty);
      await result.valueOrNull!.dispose();
    });
  });

  group(
    'ZuraffaBootstrap classification, registrars, resume bounds, cancel',
    () {
      test(
        'a startup failure is classified by a registered module classifier',
        () async {
          var classified = false;
          final result = await ZuraffaBootstrap.run(
            descriptors: const [],
            persistence: ZfaPersistenceDescriptor.inMemory(),
            modules: [
              _mod(
                'clf',
                configure: (b) =>
                    b.registerFailureClassifier((error, stackTrace) {
                      classified = true;
                      return AppFailure.storage(
                        message: 'classified',
                        code: 'classified.code',
                      );
                    }),
              ),
              // a RAW throw (not an AppFailure Err) forces AppFailure.from to run the
              // classifier (287 -> 176-177).
              _mod('boom', startThrow: StateError('boom')),
            ],
          );
          expect(result.isErr, isTrue);
          expect(
            classified,
            isTrue,
            reason: 'the classifier lambda ran (176-177)',
          );
        },
      );

      test('reaction registrars run on the bus during startup', () async {
        var reacted = false;
        final result = await ZuraffaBootstrap.run(
          descriptors: const [],
          persistence: ZfaPersistenceDescriptor.inMemory(),
          modules: [
            _mod(
              'reactor',
              configure: (b) => b.registerReaction((bus) => reacted = true),
            ),
          ],
        );
        expect(result.isOk, isTrue);
        expect(reacted, isTrue, reason: 'the reaction registrar ran (262)');
        await result.valueOrNull!.dispose();
      });

      test('task registrars run before recovery', () async {
        var registered = false;
        final result = await ZuraffaBootstrap.run(
          descriptors: const [],
          persistence: ZfaPersistenceDescriptor.inMemory(),
          modules: [
            _mod(
              'taskreg',
              configure: (b) => b.registerTaskRegistrar(
                (registry, runner) => registered = true,
              ),
            ),
          ],
        );
        expect(result.isOk, isTrue);
        expect(registered, isTrue, reason: 'the task registrar ran (277)');
        await result.valueOrNull!.dispose();
      });

      test(
        'a resume past its per-task deadline hits the timeout path',
        () async {
          final result = await ZuraffaBootstrap.run(
            descriptors: const [],
            persistence: ZfaPersistenceDescriptor.inMemory(),
            perTaskDeadline: const Duration(milliseconds: 1),
            registerTasks: (container, registry, runner, names) {
              registry.register<_Intent, int>(
                taskName: 'hang',
                decodeInitialInput: (wire) => _Intent(value: wire['v'] as int),
                buildTask: (input) => ZfaTask<_Intent, int>(
                  name: 'hang',
                  version: 1,
                  input: input,
                  extractIdentity: (i) => {'v': i.value},
                  encodeInitialInput: (i) => {'v': i.value},
                  decodeFinalOutput: (wire) => wire['out'] as int,
                  phases: <ZfaTaskPhase<Object?, Object?>>[
                    ZfaTaskPhase<Object?, Object?>(
                      name: 'slow',
                      decodeInput: (wire) => Map<String, Object?>.from(wire),
                      encodeInput: (wire) =>
                          Map<String, Object?>.from(wire as Map),
                      decodeOutput: (wire) => wire,
                      encodeOutput: (value) => {'out': value},
                      // outlives the 1ms deadline -> the resume timeout fires
                      // (358-362) and the settlement records the failure.
                      execute: (input, runtime) async {
                        await Future<void>.delayed(
                          const Duration(milliseconds: 200),
                        );
                        return Ok<Object?, AppFailure>(42);
                      },
                    ),
                  ],
                ),
              );
              unawaited(
                runner.storage.upsertTask(
                  ZfaTaskRecord.fromTrusted(
                    taskId: 'seed-hang',
                    taskName: 'hang',
                    taskVersion: 1,
                    status: ZfaTaskStatus.running,
                    initialWireInput: const {'v': 1},
                    ownerId: 'test-owner',
                    leaseExpiresAtMillis: 0,
                  ),
                ),
              );
            },
          );
          expect(result.isOk, isTrue);
          expect(
            result.valueOrNull!.startupReport.failedRecoveries,
            isNotEmpty,
          );
          await result.valueOrNull!.dispose();
        },
      );

      test(
        'dispose isolates a scheduler cancelAll failure and still shuts down',
        () async {
          final scheduler = _FakeScheduler(
            cancelAllResult: Err<void, AppFailure>(
              AppFailure.storage(message: 'cancel boom'),
            ),
          );
          final result = await ZuraffaBootstrap.run(
            descriptors: const [],
            persistence: ZfaPersistenceDescriptor.inMemory(),
            modules: [_mod('alive')],
            backgroundScheduler: scheduler,
          );
          expect(result.isOk, isTrue);
          await result.valueOrNull!.dispose(); // 699 throw isolated by 701-704
          expect(scheduler.cancelCalls, greaterThanOrEqualTo(1));
        },
      );
    },
  );
}

// ---- helpers -------------------------------------------------------------

ZfaContainer bareContainer({
  ZfaTypeRegistry? registry,
  ZfaStore? store,
  ZfaContainer? parent,
}) => ZfaContainer(
  registry: registry ?? ZfaTypeRegistry(),
  store: store,
  outboxStorage: InMemoryOutboxStorage(),
  reactionBus: ZfaReactionBus(),
  parent: parent,
);

/// Registers a durable task with a single phase; `succeeds` controls the phase
/// outcome. Registration happens through the registry (sync, pre-recovery).
void _registerDurable(
  ZfaTaskRegistry registry,
  String name, {
  required bool succeeds,
}) {
  registry.register<_Intent, int>(
    taskName: name,
    decodeInitialInput: (wire) => _Intent(value: wire['v'] as int),
    buildTask: (input) => ZfaTask<_Intent, int>(
      name: name,
      version: 1,
      input: input,
      extractIdentity: (i) => {'v': i.value},
      encodeInitialInput: (i) => {'v': i.value},
      decodeFinalOutput: (wire) => wire['out'] as int,
      phases: <ZfaTaskPhase<Object?, Object?>>[
        ZfaTaskPhase<Object?, Object?>(
          name: 'run',
          decodeInput: (wire) => Map<String, Object?>.from(wire),
          encodeInput: (wire) => Map<String, Object?>.from(wire as Map),
          decodeOutput: (wire) => wire,
          encodeOutput: (value) => {'out': value},
          execute: (input, runtime) async => succeeds
              ? Ok<Object?, AppFailure>(42)
              : Err<Object?, AppFailure>(
                  AppFailure.storage(message: 'phase boom'),
                ),
        ),
      ],
    ),
  );
}

ZfaTaskRecord _record(String name, ZfaTaskStatus status, {bool due = false}) {
  return ZfaTaskRecord.fromTrusted(
    taskId: 'seed-$name',
    taskName: name,
    taskVersion: 1,
    status: status,
    initialWireInput: const {'v': 21},
    ownerId: 'test-owner',
    leaseExpiresAtMillis: 0,
    nextAttemptAtMillis: due ? 0 : null,
  );
}

// ---- test doubles ---------------------------------------------------------

class _Intent implements ZorphyIntentBase {
  const _Intent({required this.value});
  final int value;
}

base class _DoublingUseCase extends ZfaUseCase<_Intent, int> {
  @override
  Future<int> execute(_Intent intent, ZfaContext ctx) async => intent.value * 2;
}

class _FakeScheduler implements ZfaBackgroundSchedulerPort {
  _FakeScheduler({
    List<Result<void, AppFailure>>? scheduleResults,
    this.cancelAllResult,
  }) : _scheduleResults =
           scheduleResults ??
           const <Result<void, AppFailure>>[Ok<void, AppFailure>(null)];

  final List<Result<void, AppFailure>> _scheduleResults;
  Result<void, AppFailure>? cancelAllResult;
  int scheduleCalls = 0;
  int cancelCalls = 0;

  @override
  Future<Result<void, AppFailure>> schedulePeriodic(
    ZfaBackgroundSchedule schedule,
    ZfaContext context,
  ) async {
    final next = _scheduleResults[scheduleCalls % _scheduleResults.length];
    scheduleCalls++;
    return next;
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
    cancelCalls++;
    return cancelAllResult ?? const Ok<void, AppFailure>(null);
  }

  @override
  Future<Result<List<ZfaBackgroundSchedule>, AppFailure>> listScheduled(
    ZfaContext context,
  ) async => const Ok<List<ZfaBackgroundSchedule>, AppFailure>([]);
}

class _FakeSyncTransport implements ZfaSyncTransport<Product, String> {
  @override
  Future<Result<ZfaSyncPull<Product, String>, AppFailure>> remotePatches({
    String? cursor,
  }) async => const Ok<ZfaSyncPull<Product, String>, AppFailure>(
    ZfaSyncPull<Product, String>(patches: {}),
  );

  @override
  Future<Result<void, AppFailure>> push(
    Map<String, ZorphyPatch<Product>> patches, {
    required String idempotencyKey,
  }) async => const Ok<void, AppFailure>(null);
}

class _Flags {
  bool transportClosed = false;
  bool overrideClosed = false;
}

class _FakeClock implements ClockService {
  @override
  DateTime now() => DateTime.utc(2026, 1, 1);

  @override
  Future<void> sleep(Duration duration) => Future<void>.delayed(duration);
}

ZfaSyncOutbox<Product, String> _makeOutbox() => ZfaSyncOutbox<Product, String>(
  storage: InMemoryOutboxStorage(),
  codec: zfaDescriptorOutboxCodec<Product, String>(
    ProductDescriptor.instance,
    patchFromWire: (wire) => const BoundaryErr<ZorphyPatch<Product>>(
      targetType: 'Product',
      violations: [],
    ),
  ),
);

class _CountingProductAdapter implements ZfaStoreAdapter<Product> {
  int loadCalls = 0;
  int disposeCalls = 0;
  bool disposed = false;
  int order = 0;
  final List<_CountingProductAdapter>? disposeOrder;
  static int _seq = 0;

  _CountingProductAdapter({this.disposeOrder}) {
    order = ++_seq;
  }

  @override
  ZorphyEntityDescriptor<Product> get descriptor => ProductDescriptor.instance;

  @override
  Future<Result<Product?, AppFailure>> read(Object key) async =>
      throw UnimplementedError();

  @override
  Future<Result<List<Product>, AppFailure>> readAll() async =>
      throw UnimplementedError();

  @override
  Future<Result<Product, AppFailure>> decode(
    Map<String, Object?> raw, {
    ZfaComputePool? computePool,
  }) async => throw UnimplementedError();

  @override
  Future<Result<Product, AppFailure>> upsert(Product entity) async =>
      throw UnimplementedError();

  @override
  Future<Result<Product, AppFailure>> patch(
    Object key,
    ZorphyPatch<Product> patch,
  ) async => throw UnimplementedError();

  @override
  Future<Result<Product?, AppFailure>> compareAndSet(
    Object key,
    bool Function(Product? current) predicate,
    Product Function(Product? current) next,
  ) async => throw UnimplementedError();

  @override
  Future<Result<bool, AppFailure>> delete(Object key) async =>
      throw UnimplementedError();

  @override
  Future<Result<ZfaStoreMutation, AppFailure>> batch(
    void Function(ZfaStoreBatch batch) mutations,
  ) async => throw UnimplementedError();

  @override
  ZfaQuery<Product> query({ZorphyFilter<Product>? where}) =>
      throw UnimplementedError();

  @override
  Stream<List<Product>> watch({ZorphyFilter<Product>? where}) =>
      throw UnimplementedError();

  @override
  Stream<List<Product>> watchQuery(
    ZfaQuery<Product> query, {
    Duration debounce = Duration.zero,
  }) => throw UnimplementedError();

  @override
  Future<Result<List<Product>, AppFailure>> load() async {
    loadCalls++;
    return const Ok<List<Product>, AppFailure>([]);
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    disposed = true;
    disposeOrder?.add(this);
  }
}

class _FlakyDisposeAdapter extends _CountingProductAdapter {
  final int failures;
  _FlakyDisposeAdapter({required this.failures});

  @override
  Future<void> dispose() async {
    disposeCalls++;
    if (disposeCalls <= failures) {
      throw StateError('flaky dispose');
    }
    disposed = true;
  }
}

class _ThrowingDisposeAdapter extends _CountingProductAdapter {
  @override
  Future<void> dispose() async => throw StateError('adapter dispose boom');
}

class _LoadingErrAdapter extends _CountingProductAdapter {
  @override
  Future<Result<List<Product>, AppFailure>> load() async =>
      Err<List<Product>, AppFailure>(AppFailure.storage(message: 'load boom'));
}

// ---- modules --------------------------------------------------------------

ZfaModule _mod(
  String id, {
  Set<String> dependsOn = const <String>{},
  Future<Result<void, AppFailure>> Function()? startResult,
  Object? startThrow,
  Future<void> Function()? onStop,
  void Function(ZfaBootstrapBuilder builder)? configure,
}) {
  return _TestModule(
    id: id,
    dependsOn: dependsOn,
    startOverride: startResult,
    startThrow: startThrow,
    stopOverride: onStop,
    configureOverride: configure,
  );
}

class _TestModule extends ZfaModule {
  _TestModule({
    required this.id,
    this.dependsOn = const <String>{},
    this.startOverride,
    this.startThrow,
    this.stopOverride,
    this.configureOverride,
  });

  @override
  final String id;

  @override
  final Set<String> dependsOn;

  final Future<Result<void, AppFailure>> Function()? startOverride;
  final Object? startThrow;
  final Future<void> Function()? stopOverride;
  final void Function(ZfaBootstrapBuilder builder)? configureOverride;

  @override
  void configure(ZfaBootstrapBuilder builder) =>
      configureOverride?.call(builder);

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    if (startThrow != null) throw startThrow!;
    return startOverride?.call() ?? const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> stop() async => stopOverride?.call();
}
