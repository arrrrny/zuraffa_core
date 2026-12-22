import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';

import '../store/fixtures.dart';

/// The minimal module: every member but [id] is the contract's default.
final class _DefaultModule extends ZfaModule {
  @override
  String get id => 'default';
}

/// A task storage double: the builder tests only need a runner instance.
final class _NoopTaskStorage implements ZfaTaskStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A module that composes durable wiring through [configure].
final class _ComposingModule extends ZfaModule {
  _ComposingModule(this.id, {required this.onConfigure});

  @override
  final String id;

  final void Function(ZfaBootstrapBuilder builder) onConfigure;

  @override
  void configure(ZfaBootstrapBuilder builder) => onConfigure(builder);
}

/// A module that records the lifecycle hooks the bootstrap drives.
final class _LifecycleModule extends ZfaModule {
  _LifecycleModule(
    this.id, {
    Set<String> dependencies = const <String>{},
    required this.events,
  }) : dependsOn = dependencies;

  @override
  final String id;

  @override
  final Set<String> dependsOn;

  final List<String> events;

  @override
  void registerDescriptors(ZfaTypeRegistry registry) {
    events.add('registerDescriptors:$id');
    registry.register(ProductDescriptor.instance);
  }

  @override
  void configure(ZfaBootstrapBuilder builder) {
    events.add('configure:$id');
    builder.registerReaction((bus) => bus.onSuccess<int, int>((n, _) => n + 1));
  }

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    events.add('start:$id:${context.traceId.isNotEmpty}');
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> stop() async {
    events.add('stop:$id');
  }
}

AppFailure? _classify(Object error, StackTrace? stackTrace) =>
    error is StateError ? AppFailure.unexpected(message: error.message) : null;

void main() {
  group('ZfaModule lifecycle contract (#291)', () {
    test('the defaults declare no dependency and do no work', () async {
      final module = _DefaultModule();
      final registry = ZfaTypeRegistry();
      final builder = ZfaBootstrapBuilder();

      expect(module.id, 'default');
      expect(module.dependsOn, isEmpty);

      module.registerDescriptors(registry);
      expect(registry.typeNames, isEmpty);

      module.configure(builder);
      expect(builder.storeAdapters, isEmpty);
      expect(builder.failureClassifiers, isEmpty);
      expect(builder.reactionRegistrars, isEmpty);
      expect(builder.taskRegistrars, isEmpty);
      expect(builder.backgroundSchedules, isEmpty);

      final started = await module.start(ZfaContext.root());
      expect(started, isA<Ok<void, AppFailure>>());
      expect(started.isOk, isTrue);

      // stop is idempotent and safe when start() did nothing.
      await module.stop();
      await module.stop();
    });

    test('a module carries its declared dependencies', () {
      final module = _LifecycleModule(
        'session',
        dependencies: const <String>{'dart_curl', 'storage'},
        events: <String>[],
      );

      expect(module.dependsOn, <String>{'dart_curl', 'storage'});
    });

    test('the three phases run in bootstrap order', () async {
      final events = <String>[];
      final module = _LifecycleModule('dart_curl', events: events);
      final registry = ZfaTypeRegistry();
      final builder = ZfaBootstrapBuilder();
      final context = ZfaContext.root();

      // Phase 1: sync, pre-storage.
      module.registerDescriptors(registry);
      expect(registry.contains(ProductDescriptor.instance.typeName), isTrue);
      // Phase 2: sync, pre-storage.
      module.configure(builder);
      expect(builder.reactionRegistrars, hasLength(1));
      // Phase 3: async, post-hydration.
      await module.start(context);
      // Reverse-order teardown.
      await module.stop();

      expect(events, <String>[
        'registerDescriptors:dart_curl',
        'configure:dart_curl',
        'start:dart_curl:true',
        'stop:dart_curl',
      ]);
    });
  });

  group('ZfaBootstrapBuilder (#291)', () {
    test('a fresh builder collects nothing', () {
      final builder = ZfaBootstrapBuilder();

      expect(builder.storeAdapters, isEmpty);
      expect(builder.failureClassifiers, isEmpty);
      expect(builder.reactionRegistrars, isEmpty);
    });

    test('registerStoreAdapter collects the typed adapter', () {
      final builder = ZfaBootstrapBuilder();
      final store = ZfaStore(
        registry: ZfaTypeRegistry([ProductDescriptor.instance]),
      );
      final adapter = InMemoryZfaStore<Product>(
        store: store,
        descriptor: ProductDescriptor.instance,
      );

      builder.registerStoreAdapter(adapter);

      expect(builder.storeAdapters, hasLength(1));
      expect(builder.storeAdapters.single, same(adapter));
      store.dispose();
    });

    test('registerFailureClassifier collects the classifier and it '
        'classifies', () {
      final builder = ZfaBootstrapBuilder();
      builder.registerFailureClassifier(_classify);

      expect(builder.failureClassifiers, hasLength(1));
      final classifier = builder.failureClassifiers.single;
      final classified = classifier(StateError('boom'), StackTrace.current);
      expect(classified, isA<AppFailure>());
      expect(classified!.message, 'boom');
      expect(
        classifier(ArgumentError('other'), null),
        isNull,
        reason: 'a classifier that does not match answers null',
      );
    });

    test('buildFailureClassifier chains registered classifiers into '
        'AppFailure.from', () {
      final builder = ZfaBootstrapBuilder();
      final runtimeClassifier = ZfaRuntimeTypeFailureClassifier<AppFailure>({
        'FormatException': (error, _) => AppFailure.network(
          message: 'fmt:$error',
          reason: NetworkFailureReason.offline,
        ),
      });
      builder
        ..registerFailureClassifier(_classify)
        ..registerFailureClassifier(runtimeClassifier.classify);

      final chain = builder.buildFailureClassifier();
      expect(chain.classifiers, hasLength(2));

      final first = AppFailure.from(StateError('boom'), null, chain);
      expect(first, isA<UnexpectedFailure>());
      expect(first.message, 'boom');

      final second = AppFailure.from(const FormatException('bad'), null, chain);
      expect(second, isA<NetworkFailure>());
      expect((second as NetworkFailure).reason, NetworkFailureReason.offline);

      final fallback = AppFailure.from(ArgumentError('miss'), null, chain);
      expect(fallback, isA<UnexpectedFailure>());
      expect(fallback.message, contains('miss'));
    });

    test('registerReaction collects a reaction registrar and it registers '
        'on a bus', () {
      final builder = ZfaBootstrapBuilder();
      builder.registerReaction(
        (bus) => bus.onSuccess<int, int>((n, _) => n + 1),
      );

      expect(builder.reactionRegistrars, hasLength(1));
      final bus = ZfaReactionBus();
      builder.reactionRegistrars.single(bus);
      expect(bus.reactions, hasLength(1));
      expect(bus.reactions.single.reactionId, 'reaction-0');
    });

    test('registerTaskRegistrar collects the registrars in order and hands '
        'each the registry and runner', () {
      final builder = ZfaBootstrapBuilder();
      final calls = <String>[];
      final firstRegistry = ZfaTaskRegistry();
      final secondRegistry = ZfaTaskRegistry();
      final runner = ZfaTaskRunner(
        storage: _NoopTaskStorage(),
        ownerId: 'builder-test',
      );
      ZfaTaskRegistry? seenRegistry;
      ZfaTaskRunner? seenRunner;

      builder
        ..registerTaskRegistrar((registry, taskRunner) {
          calls.add('first');
          seenRegistry = registry;
          seenRunner = taskRunner;
        })
        ..registerTaskRegistrar((_, _) => calls.add('second'));

      expect(builder.taskRegistrars, hasLength(2));
      builder.taskRegistrars[0](firstRegistry, runner);
      builder.taskRegistrars[1](secondRegistry, runner);

      expect(calls, <String>['first', 'second']);
      expect(seenRegistry, same(firstRegistry));
      expect(seenRunner, same(runner));
    });

    test('registerBackgroundSchedule collects the schedules in order', () {
      final builder = ZfaBootstrapBuilder();
      const first = ZfaBackgroundSchedule(
        id: 'facet-sweep',
        taskName: 'hydrateFacet',
        interval: Duration(minutes: 15),
      );
      const second = ZfaBackgroundSchedule(
        id: 'resume-due',
        taskName: 'resumeDue',
        interval: Duration(minutes: 1),
        requiresNetwork: true,
      );

      builder
        ..registerBackgroundSchedule(first)
        ..registerBackgroundSchedule(second);

      expect(builder.backgroundSchedules, <ZfaBackgroundSchedule>[
        first,
        second,
      ]);
    });

    test('modules compose their task registrars and background schedules '
        'through configure', () {
      const schedule = ZfaBackgroundSchedule(
        id: 'facet-sweep',
        taskName: 'hydrateFacet',
        interval: Duration(minutes: 15),
      );
      final builder = ZfaBootstrapBuilder();
      final calls = <String>[];
      final runner = ZfaTaskRunner(
        storage: _NoopTaskStorage(),
        ownerId: 'builder-test',
      );
      final modules = <ZfaModule>[
        _ComposingModule(
          'scraper',
          onConfigure: (builder) => builder
            ..registerTaskRegistrar((_, _) => calls.add('scraper-task'))
            ..registerBackgroundSchedule(schedule),
        ),
        _ComposingModule(
          'session',
          onConfigure: (builder) => builder.registerTaskRegistrar(
            (_, _) => calls.add('session-task'),
          ),
        ),
      ];

      for (final module in modules) {
        module.configure(builder);
      }

      expect(builder.taskRegistrars, hasLength(2));
      expect(builder.backgroundSchedules, <ZfaBackgroundSchedule>[schedule]);
      for (final registrar in builder.taskRegistrars) {
        registrar(ZfaTaskRegistry(), runner);
      }
      expect(calls, <String>['scraper-task', 'session-task']);
    });

    test('the getters are read-only views of the collected state', () {
      final builder = ZfaBootstrapBuilder();

      expect(() => builder.storeAdapters.clear(), throwsUnsupportedError);
      expect(() => builder.failureClassifiers.clear(), throwsUnsupportedError);
      expect(() => builder.reactionRegistrars.clear(), throwsUnsupportedError);
      expect(() => builder.taskRegistrars.clear(), throwsUnsupportedError);
      expect(() => builder.backgroundSchedules.clear(), throwsUnsupportedError);
    });
  });
}
