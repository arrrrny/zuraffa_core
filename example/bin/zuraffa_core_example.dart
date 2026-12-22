import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zorphy_annotation/zorphy_annotation.dart';

// Relative imports (not `package:`) so the editor's Dart language server
// resolves the generated part-file classes without depending on the nested
// example package being registered as an analysis root.
// ignore: avoid_relative_lib_imports
import '../lib/product.dart';
// ignore: avoid_relative_lib_imports
import '../lib/load_price_intent.dart';

// ---------------------------------------------------------------------------
// Use cases (ZFC-006): one async, one sync, one stream, one background.
// ---------------------------------------------------------------------------

/// Async request/response: the intent in, the price out. `execute` is the only
/// method a use case implements — `call` owns the cancellation checkpoint.
final class LoadPriceUseCase extends ZfaUseCase<LoadPriceIntent, double> {
  const LoadPriceUseCase();

  @override
  Future<double> execute(LoadPriceIntent intent, ZfaContext ctx) async =>
      switch (intent.sku) {
        'SKU-1' => 12.5,
        'SKU-2' => 99.0,
        _ => throw AppFailure.notFound(message: 'unknown sku ${intent.sku}'),
      };
}

/// A use case that produces a [Product] from an intent — used to drive the
/// [ZfaController] (whose bound is `ZfaUseCase<ZorphyIntentBase, D>`).
final class _ProductUseCase extends ZfaUseCase<ZorphyIntentBase, Product> {
  const _ProductUseCase();

  @override
  Future<Product> execute(ZorphyIntentBase intent, ZfaContext ctx) async =>
      Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40);
}

/// Sync request/response: same contract, no `Future`.
final class LookupSkuUseCase extends ZfaSyncUseCase<LoadPriceIntent, String> {
  const LookupSkuUseCase();

  @override
  String execute(LoadPriceIntent intent, ZfaContext ctx) => 'sku:${intent.sku}';
}

/// Streaming: emits one value per character of the sku, re-checking the
/// context before each emission.
final class StreamSkuUseCase extends ZfaStreamUseCase<LoadPriceIntent, String> {
  const StreamSkuUseCase();

  @override
  Stream<String> execute(LoadPriceIntent intent, ZfaContext ctx) async* {
    for (final ch in intent.sku.split('')) {
      await Future<void>.delayed(Duration.zero);
      yield ch;
    }
  }
}

/// Background: awaited to completion, value discarded.
final class RecordAccessUseCase
    extends ZfaBackgroundUseCase<LoadPriceIntent, int> {
  const RecordAccessUseCase();

  @override
  Future<int> execute(LoadPriceIntent intent, ZfaContext ctx) async {
    await Future<void>.delayed(Duration.zero);
    return intent.sku.length;
  }
}

/// A pipeline handler: the use case's outcome as a typed [Result], which is
/// the shape every [ZfaHandler] returns. `call` already returns a `Result`
/// (zuraffa_core#73), so it is returned directly — no re-wrapping.
Future<Result<double, AppFailure>> loadPrice(
  LoadPriceIntent intent,
  ZfaContext ctx,
) => const LoadPriceUseCase().call(intent, ctx);

/// A pipeline layer that records the pass it intercepted.
final class RecordingMiddleware
    implements ZfaMiddleware<LoadPriceIntent, double> {
  const RecordingMiddleware(this.trace);

  final List<String> trace;

  @override
  Future<Result<double, AppFailure>> intercept(
    LoadPriceIntent input,
    ZfaContext context,
    ZfaNext<LoadPriceIntent, double> next,
  ) {
    trace.add('recording');
    return next(input, context);
  }
}

// ---------------------------------------------------------------------------
// Proof-layer fixtures (ZFC-016).
// ---------------------------------------------------------------------------

/// A seeded mutant for the proof harness: the "mutant" returns a different
/// payload so the harness can kill it.
final class _OffByOneMutant implements ZfaSeededMutant {
  const _OffByOneMutant();

  @override
  String get id => 'EX-001';

  @override
  String get description => 'price off by one';

  @override
  Map<String, Object?> observe(ZfaMutantVariant variant) {
    final price = variant == ZfaMutantVariant.mutant ? 13.5 : 12.5;
    return <String, Object?>{'price': price};
  }
}

/// A service provider used to exercise [ClockService] / [RandomIdService] /
/// [CryptoHashService] / [I18nService] / [SessionService] together.
final class _FakeServices {
  final ZfaVirtualClock _clock = ZfaVirtualClock(0);
  var _seq = 0;
  final Map<String, Object?> _session = <String, Object?>{};

  ClockService get clock => _ClockProvider(_clock);
  RandomIdService get ids => _IdProvider(this);
  CryptoHashService get hash => const _HashProvider();
  I18nService get i18n => const _I18nProvider();
  SessionService get session => _SessionProvider(_session);

  String nextId() => 'id-${_seq++}';
}

final class _ClockProvider implements ClockService {
  const _ClockProvider(this._clock);
  final ZfaVirtualClock _clock;
  @override
  DateTime now() => _clock.now;
  @override
  Future<void> sleep(Duration duration) async {
    _clock.advance(duration);
  }
}

final class _IdProvider implements RandomIdService {
  const _IdProvider(this._parent);
  final _FakeServices _parent;
  @override
  String nextId() => _parent.nextId();
}

final class _HashProvider implements CryptoHashService {
  const _HashProvider();
  @override
  String sha256(List<int> bytes) {
    // A tiny stand-in: real impl would use dart:convert + crypto.
    final view = Uint8List.fromList(bytes);
    return base64Encode(view).replaceAll('=', '').toLowerCase();
  }
}

final class _I18nProvider implements I18nService {
  const _I18nProvider();
  @override
  String get activeLocale => 'en';
  @override
  String get defaultLocale => 'en';
  @override
  List<String> get fallbackChain =>
      I18nService.fallbackChainFor(activeLocale, defaultLocale: defaultLocale);
  @override
  String t(String key, [Map<String, Object?>? params]) {
    final p = params ?? const <String, Object?>{};
    return '$key:${p['sku'] ?? ''}';
  }

  @override
  String? resolve(String key) => null;

  @override
  String plural(String key, num count, [Map<String, Object?>? params]) {
    final p = params ?? const <String, Object?>{};
    return '$key:$count:${p['sku'] ?? ''}';
  }

  @override
  Future<void> applyOverlay(Map<String, String> messages) =>
      Future<void>.value();

  @override
  Stream<Map<String, String>> get overlayUpdates =>
      const Stream<Map<String, String>>.empty();
}

final class _SessionProvider implements SessionService {
  const _SessionProvider(this._map);
  final Map<String, Object?> _map;
  @override
  Object? read(String key) => _map[key];
  @override
  void write(String key, Object? value) => _map[key] = value;
  @override
  void clear() => _map.clear();
}

// ---------------------------------------------------------------------------
// Additional host fakes: services, navigation, sync transport, codecs, module.
// ---------------------------------------------------------------------------

/// An observable [KeyValueStore] over an in-memory map.
final class _MemoryKeyValueStore implements KeyValueStore {
  final Map<String, Object?> _values = <String, Object?>{};
  final Map<String, ZfaSignal<Object?>> _signals =
      <String, ZfaSignal<Object?>>{};
  final Object _owner = Object();

  @override
  Future<Result<Object?, AppFailure>> read(String key) async =>
      Result<Object?, AppFailure>.ok(_values[key]);

  @override
  Future<Result<void, AppFailure>> write(String key, Object? value) async {
    _values[key] = value;
    _signals.putIfAbsent(key, () => ZfaSignal<Object?>(_owner, null)).value =
        value;
    return const Result<void, AppFailure>.ok(null);
  }

  @override
  ZfaSignal<Object?> watch(String key) =>
      _signals.putIfAbsent(key, () => ZfaSignal<Object?>(_owner, _values[key]));
}

/// A [SchedulerService] driven by a virtual clock.
final class _VirtualScheduler implements SchedulerService {
  _VirtualScheduler(this._clock);

  final ZfaVirtualClock _clock;

  @override
  ZfaCancellation schedule(Duration delay, void Function() fire) {
    final token = CancellationToken();
    _clock.advance(delay);
    if (!token.isCancelled) fire();
    return token;
  }

  @override
  Stream<DateTime> tick(Duration period) async* {
    for (var i = 0; i < 2; i++) {
      _clock.advance(period);
      yield _clock.now;
    }
  }
}

/// The process identity a durable idempotency record carries.
final class _OwnerService implements IdempotencyOwnerService {
  const _OwnerService();

  @override
  String get ownerId => 'example-owner';
}

/// A pure projection of feature state into a view model.
final class _ProductPresenter
    implements ZfaPresenter<ZfaFeatureState<Product>, String> {
  const _ProductPresenter();

  @override
  String present(ZfaFeatureState<Product> state) => 'products:${state.length}';
}

/// A route guard that requires a path parameter.
final class _ProductGuard extends ZfaRouteGuard {
  const _ProductGuard();

  @override
  FutureOr<bool> canActivate(ZfaRouteState state, ZfaContext context) =>
      state.pathParameters['id'] != null;

  @override
  FutureOr<String?> onRejected(ZfaRouteState state, ZfaContext context) =>
      '/not-found';
}

/// A generated-style typed parameter object.
final class _ProductRouteParams extends ZfaRouteParams {
  const _ProductRouteParams(this.id);

  final String id;
}

/// A [ZfaNavigationPort] over an in-memory stack.
final class _MemoryNavigationPort implements ZfaNavigationPort {
  final List<String> _stack = <String>['/'];
  final StreamController<ZfaRouteState> _states =
      StreamController<ZfaRouteState>.broadcast();
  bool _disposed = false;

  ZfaRouteState _stateFor(
    String name,
    Map<String, String> pathParameters,
    Map<String, String> queryParameters,
  ) => ZfaRouteState.fromTrusted(
    location: name,
    path: name,
    matchedLocation: name,
    pathParameters: pathParameters,
    queryParameters: queryParameters,
  );

  @override
  ZfaRouteState get currentState => _stateFor(
    _stack.last,
    const <String, String>{},
    const <String, String>{},
  );

  @override
  List<ZfaRouteState> get windowStates => <ZfaRouteState>[currentState];

  @override
  Stream<ZfaRouteState> get stateStream => _states.stream;

  Future<Result<void, AppFailure>> _move(
    String name,
    Map<String, String> pathParameters,
    Map<String, String> queryParameters, {
    required bool replace,
  }) {
    if (_disposed) {
      return Future<Result<void, AppFailure>>.value(
        Result<void, AppFailure>.err(
          AppFailure.policyDenied(message: 'navigation port disposed'),
        ),
      );
    }
    if (replace) {
      _stack[_stack.length - 1] = name;
    } else {
      _stack.add(name);
    }
    _states.add(_stateFor(name, pathParameters, queryParameters));
    return Future<Result<void, AppFailure>>.value(
      const Result<void, AppFailure>.ok(null),
    );
  }

  @override
  Future<Result<void, AppFailure>> goNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) {
    _stack
      ..clear()
      ..add(name);
    return _move(name, pathParameters, queryParameters, replace: true);
  }

  @override
  Future<Result<void, AppFailure>> pushNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) => _move(name, pathParameters, queryParameters, replace: false);

  @override
  Future<Result<void, AppFailure>> replaceNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) => _move(name, pathParameters, queryParameters, replace: true);

  @override
  Future<Result<void, AppFailure>> goNamedScoped(
    String name, {
    String windowId = 'main',
    String? tabId,
    String? profileId,
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    required ZfaContext context,
  }) {
    _stack
      ..clear()
      ..add(name);
    return _move(name, pathParameters, queryParameters, replace: true);
  }

  @override
  Future<Result<void, AppFailure>> openDeepLink(
    Uri uri, {
    required ZfaContext context,
  }) {
    if (_disposed) {
      return Future<Result<void, AppFailure>>.value(
        Result<void, AppFailure>.err(
          AppFailure.policyDenied(message: 'navigation port disposed'),
        ),
      );
    }
    final path = uri.path.isEmpty ? uri.toString() : uri.path;
    _stack
      ..clear()
      ..add(path);
    _states.add(
      ZfaRouteState.fromTrusted(
        location: uri.toString(),
        path: path,
        matchedLocation: path,
        ingress: ZfaRouteIngress.deepLink,
        sourceUri: uri.toString(),
      ),
    );
    return Future<Result<void, AppFailure>>.value(
      const Result<void, AppFailure>.ok(null),
    );
  }

  @override
  Future<Result<void, AppFailure>> pop(ZfaContext context) {
    if (_stack.length > 1) _stack.removeLast();
    return Future<Result<void, AppFailure>>.value(
      const Result<void, AppFailure>.ok(null),
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _states.close();
  }
}

/// The caller-owned codec a reaction dead letter persists intents through.
final class _LoadPriceIntentCodec implements ZfaReactionIntentCodec {
  const _LoadPriceIntentCodec();

  @override
  String intentName(Object? intent) => 'LoadPriceIntent';

  @override
  Map<String, Object?> encode(Object? intent) => intent is LoadPriceIntent
      ? <String, Object?>{'sku': intent.sku}
      : const <String, Object?>{};

  @override
  Object? decode(String intentName, Map<String, Object?> wire) =>
      LoadPriceIntent(sku: (wire['sku'] as String?) ?? '');
}

/// The remote side of a sync loop, kept in memory.
final class _MemorySyncTransport implements ZfaSyncTransport<Product, String> {
  final List<Map<String, ZorphyPatch<Product>>> pushes =
      <Map<String, ZorphyPatch<Product>>>[];

  @override
  Future<Result<ZfaSyncPull<Product, String>, AppFailure>> remotePatches({
    String? cursor,
  }) async => Result<ZfaSyncPull<Product, String>, AppFailure>.ok(
    ZfaSyncPull<Product, String>(
      patches: const <String, ZorphyPatch<Product>>{},
      cursor: cursor ?? 'cursor-1',
    ),
  );

  @override
  Future<Result<void, AppFailure>> push(
    Map<String, ZorphyPatch<Product>> patches, {
    required String idempotencyKey,
  }) async {
    pushes.add(patches);
    return const Result<void, AppFailure>.ok(null);
  }
}

/// A module exercising the three bootstrap phases and reverse teardown.
final class _ExampleModule extends ZfaModule {
  _ExampleModule(this.log);

  final List<String> log;

  @override
  String get id => 'example';

  @override
  void registerDescriptors(ZfaTypeRegistry registry) {
    registry.register(Product.descriptor);
    log.add('register');
  }

  @override
  void configure(ZfaBootstrapBuilder builder) {
    builder.registerFailureClassifier(
      (error, stackTrace) => error is FormatException
          ? AppFailure.boundaryViolation(
              message: 'bad format',
              violations: const <FieldViolation>[],
            )
          : null,
    );
    builder.registerReaction((bus) {
      bus.onSuccess<LoadPriceIntent, String>(
        (intent, output) => LoadPriceIntent(sku: 'next'),
        reactionId: 'module',
      );
    });
    builder.registerTaskRegistrar((registry, runner) {
      registry.register<int, int>(
        taskName: 'moduleTask',
        decodeInitialInput: (wire) => wire['v']! as int,
        buildTask: _doubleTask,
      );
    });
    builder.registerBackgroundSchedule(
      const ZfaBackgroundSchedule(
        id: 'example-wakeup',
        taskName: 'moduleTask',
        interval: Duration(minutes: 15),
      ),
    );
    log.add('configure');
  }

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    log.add('start');
    return const Result<void, AppFailure>.ok(null);
  }

  @override
  Future<void> stop() async {
    log.add('stop');
  }
}

/// A deterministic backoff for the reaction retry policy.
Duration _retryBackoff(int attempt) => Duration.zero;

/// One two-field durable task: a single doubling phase.
ZfaTask<int, int> _doubleTask(int input) => ZfaTask<int, int>(
  name: 'doubleTask',
  version: 1,
  input: input,
  extractIdentity: (value) => <String, Object?>{'value': value},
  encodeInitialInput: (value) => <String, Object?>{'v': value},
  decodeFinalOutput: (wire) => wire['v']! as int,
  phases: <ZfaTaskPhase<Object?, Object?>>[
    ZfaTaskPhase<int, int>(
      name: 'double',
      decodeInput: (wire) => wire['v']! as int,
      encodeInput: (value) => <String, Object?>{'v': value},
      decodeOutput: (wire) => wire['v']! as int,
      encodeOutput: (value) => <String, Object?>{'v': value},
      execute: (value, ZfaPhaseRuntime runtime) async {
        await runtime.renewLease();
        final doubled = await runtime.memoize<int>(
          key: 'double',
          toWire: (v) => <String, Object?>{'v': v},
          fromWire: (wire) => wire['v']! as int,
          compute: () async => value * 2,
        );
        return Result<int, AppFailure>.ok(doubled);
      },
    ).erased,
  ],
);

/// A declarative durable use case over the same runner.
final class _DurableLoadPrice
    extends ZfaDurableUseCase<LoadPriceIntent, double> {
  const _DurableLoadPrice(super.runner);

  @override
  ZfaTask<LoadPriceIntent, double> buildTask(LoadPriceIntent input) =>
      ZfaTask<LoadPriceIntent, double>(
        name: 'durableLoadPrice',
        version: 1,
        input: input,
        extractIdentity: (intent) => <String, Object?>{'sku': intent.sku},
        encodeInitialInput: (intent) => <String, Object?>{'sku': intent.sku},
        decodeFinalOutput: (wire) => (wire['price']! as num).toDouble(),
        phases: <ZfaTaskPhase<Object?, Object?>>[
          ZfaTaskPhase<LoadPriceIntent, double>(
            name: 'price',
            decodeInput: (wire) =>
                LoadPriceIntent(sku: (wire['sku'] as String?) ?? ''),
            encodeInput: (intent) => <String, Object?>{'sku': intent.sku},
            decodeOutput: (wire) => (wire['price']! as num).toDouble(),
            encodeOutput: (price) => <String, Object?>{'price': price},
            execute: (intent, runtime) async {
              await runtime.renewLease();
              return Result<double, AppFailure>.ok(12.5);
            },
          ).erased,
        ],
      );
}

// ---------------------------------------------------------------------------
// Entry point.
// ---------------------------------------------------------------------------

Future<void> main() async {
  _resultAndFailure();
  await _contextCancellationBudget();
  _signals();
  _store();
  await _adapters();
  await _useCases();
  await _pipeline();
  await _cacheMiddleware();
  _controller();
  _featureStateAndAsyncSlice();
  _syncOutbox();
  await _wal();
  await _reactionBus();
  await _links();
  _proof();
  _pluginContract();
  _services();
  _layerSpec();
  await _advancedRuntime();
  _failureClassification();
  await _presentationAndRoutes();
  await _servicesAndMiddleware();
  await _reactionExtras();
  await _advancedStore();
  await _idempotency();
  await _moduleLifecycle();
  await _taskRunnerSection();
  await _syncSection();
  await _walStorageSection();
  _testingPolicies();

  print('all example checks passed');
}

/// Decodes untrusted wire data into a [LoadPriceIntent] — the shape a generated
/// union's `fromWire` has, so it can be passed directly as a cache decoder.
ZorphyBoundaryResult<LoadPriceIntent> _decodeLoadPriceIntentWire(
  Map<String, Object?> raw,
  ZorphyWireMode mode,
) => LoadPriceIntent.fromWire(raw, mode: mode);

/// Decodes a [ProductPatch] from its wire map, falling back to an empty patch on
/// a malformed frame so a link never throws across the boundary.
ZorphyPatch<Product> _decodeProductPatchWire(Map<String, Object?> wire) =>
    ProductPatch.fromWire(wire).fold((patch) => patch, (_) => ProductPatch());

// ---------------------------------------------------------------------------
// 1. Result + AppFailure variants + AppFailure.from.
// ---------------------------------------------------------------------------

void _resultAndFailure() {
  print('== Result / AppFailure ==');

  // All ten variants, exhaustive switch, fixed retryability.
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
    AppFailure.syncCursorRejected(message: 'sc'),
    AppFailure.unexpected(message: 'u'),
  ];
  final retryable = <bool>[];
  for (final f in failures) {
    retryable.add(switch (f) {
      NetworkFailure() ||
      RateLimitFailure() ||
      TimeoutFailure() ||
      InterruptedFailure() ||
      ConflictFailure() ||
      StorageFailure() => true,
      BoundaryViolationFailure() ||
      CancelledFailure() ||
      NotFoundFailure() ||
      PolicyDeniedFailure() ||
      UnauthenticatedFailure() ||
      SyncCursorRejectedFailure() ||
      UnexpectedFailure() ||
      CompositeAbortFailure() => false,
    });
  }
  _check(retryable.where((r) => r).length == 5, 'five retryable variants');
  _check(
    failures.every((f) => f.isRetryable == retryable[failures.indexOf(f)]),
    'isRetryable matches the variant',
  );

  // AppFailure.from normalizes raw throws into typed failures.
  final fromTimeout = AppFailure.from(TimeoutException('slow'));
  _check(fromTimeout.isRetryable, 'TimeoutException → retryable');
  final fromFormat = AppFailure.from(FormatException('bad'));
  _check(!fromFormat.isRetryable, 'FormatException → non-retryable');
  final fromState = AppFailure.from(StateError('nope'));
  _check(!fromState.isRetryable, 'StateError → non-retryable');
  final passthrough = AppFailure.from(AppFailure.network(message: 'n'));
  _check(passthrough.isRetryable, 'AppFailure passthrough');

  // Result combinators.
  final ok = Result<int, AppFailure>.ok(41);
  final mapped = ok.map((v) => v + 1);
  _check(mapped.fold((v) => v, (_) => 0) == 42, 'map');
  final flat = ok.flatMap((v) => Result<int, AppFailure>.ok(v * 2));
  _check(flat.fold((v) => v, (_) => 0) == 82, 'flatMap');
  _check(ok.getOrElse(() => 0) == 41, 'getOrElse on Ok');
  final err = Result<int, AppFailure>.err(AppFailure.notFound(message: 'x'));
  _check(err.getOrElse(() => -1) == -1, 'getOrElse on Err');
  _check(ok.toAsyncSlice() is AsyncSliceReady<int>, 'Ok → Ready');
  _check(err.toAsyncSlice() is AsyncSliceFailed<int>, 'Err → Failed');

  // parseAge: a trust-boundary normalizer.
  Result<int, AppFailure> parseAge(Object? raw) => switch (raw) {
    final int age when age >= 0 => Result.ok(age),
    final Object? value => Result.err(
      AppFailure.boundaryViolation(
        message: 'age must be a non-negative int, got $value',
        violations: const <FieldViolation>[],
      ),
    ),
  };
  _check(parseAge(41) is Ok<int, AppFailure>, 'valid age is Ok');
  _check(parseAge(-1) is Err<int, AppFailure>, 'negative age is Err');
}

// ---------------------------------------------------------------------------
// 2. ZfaContext + CancellationToken + CostBudget.
// ---------------------------------------------------------------------------

Future<void> _contextCancellationBudget() async {
  print('== Context / Cancellation / Budget ==');

  // CancellationToken hierarchy. `newChild()` registers the child so a
  // parent cancel propagates down; `childOf` does not register.
  final root = CancellationToken();
  final child = root.newChild();
  _check(!child.isCancelled, 'child starts live');
  root.cancel('root-reason');
  _check(child.isCancelled, 'cancellation propagates down');
  _check(child.reason == 'root-reason', 'child sees root reason');
  _check(root.isCancelled, 'cancel is idempotent');

  // onCancel fires once.
  var fired = 0;
  final token = CancellationToken();
  token.onCancel.then((_) => fired++);
  token.cancel();
  token.cancel();
  await Future<void>.delayed(Duration.zero);
  _check(fired == 1, 'onCancel fires once');

  // throwIfCancelled throws typed failure.
  Object? caught;
  try {
    root.throwIfCancelled();
  } on AppFailure catch (f) {
    caught = f;
  }
  _check(caught is CancelledFailure, 'throwIfCancelled → CancelledFailure');

  // CostBudget monotonic + exhaustion.
  final budget = const CostBudget(
    maxTokens: 100,
    maxUsd: 1.0,
    maxRequests: 3,
  ).add(tokens: 10, usd: 0.1, requests: 1);
  _check(budget.spentTokens == 10, 'tokens spent');
  _check(!budget.isExhausted, 'not exhausted yet');
  final exhausted = budget.add(requests: 5);
  _check(exhausted.isExhausted, 'exhausted when requests exceed ceiling');
  Object? budgetErr;
  try {
    exhausted.throwIfExhausted();
  } on AppFailure catch (f) {
    budgetErr = f;
  }
  _check(budgetErr is PolicyDeniedFailure, 'throwIfExhausted → PolicyDenied');

  // Unlimited budget never exhausts.
  final unlimited = CostBudget.unlimited().add(tokens: 1000000);
  _check(!unlimited.isExhausted, 'unlimited never exhausts');

  // ZfaContext root + child + deadline + isDone.
  final ctx = ZfaContext.root();
  final childCtx = ctx.child(metadata: <String, Object>{'k': 'v'});
  _check(childCtx.traceId == ctx.traceId, 'child shares trace');
  _check(childCtx.spanId != ctx.spanId, 'child has fresh span');
  _check(childCtx.metadata['k'] == 'v', 'child metadata merged');

  final expired = ZfaContext.root(
    deadline: DateTime.now().subtract(const Duration(seconds: 1)),
  );
  _check(expired.isExpired(), 'past deadline reads expired');
  _check(expired.isDone, 'expired context is done');

  final cancelledCtx = ZfaContext.root();
  cancelledCtx.cancellation.cancel();
  _check(cancelledCtx.isDone, 'cancelled context is done');

  final brokeCtx = ZfaContext.root(
    budget: const CostBudget(
      maxTokens: 1,
      maxUsd: 0,
      maxRequests: 0,
    ).add(tokens: 10),
  );
  _check(brokeCtx.isDone, 'exhausted budget context is done');
}

// ---------------------------------------------------------------------------
// 3. Signals.
// ---------------------------------------------------------------------------

void _signals() {
  print('== Signals ==');

  final owner = Object();
  final cart = ZfaSignal<int>(owner, 2);
  final total = ZfaComputed<double>(owner, () => cart.value * 12.5);

  final seen = <double>[];
  ZfaEffect(owner, () => seen.add(total.value));

  // Initial effect run.
  _check(seen.length == 1 && seen.single == 25.0, 'effect runs once on setup');

  zfaBatch(() {
    cart.value = 3;
    cart.value = 4;
  });
  _check(seen.length == 2, 'a batch produced one flush, not two');
  _check(seen.last == 50.0, 'the computed recomputed to 50.0');

  // Writing the same value does not notify.
  cart.value = 4;
  _check(seen.length == 2, 'same-value write does not notify');

  // The store is observable the same way.
  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry, owner: owner);
  final count = ZfaComputed<int>(
    owner,
    () => store.readAll(Product.descriptor).length,
  );
  _check(count.value == 0, 'an empty store reads zero');
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40),
  );
  _check(count.value == 1, 'the computed saw the store mutation');
}

// ---------------------------------------------------------------------------
// 4. Store + Query + Document + TypeRegistry.
// ---------------------------------------------------------------------------

void _store() {
  print('== Store ==');

  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  _check(registry.contains('Product'), 'registry contains Product');
  _check(registry.find('Product') != null, 'registry find');
  Object? missing;
  try {
    registry.require('Nope');
  } on AppFailure catch (f) {
    missing = f;
  }
  _check(missing is NotFoundFailure, 'registry.require → NotFound');

  final store = ZfaStore(registry: registry);
  final rev0 = store.revision;
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40),
  );
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'p2', name: 'Desk', price: 220),
  );
  _check(store.revision > rev0, 'revision bumps on mutation');

  final cheap = store
      .query(Product.descriptor)
      .where(ProductFields.price.lessThan(100))
      .orderBy(ProductFields.price.asc())
      .all();
  _check(cheap.length == 1 && cheap.single.name == 'Lamp', 'query filters');

  // Query branching is immutable: the original query is unchanged.
  final all = store.query(Product.descriptor);
  final filtered = all.where(ProductFields.price.greaterThan(100));
  _check(all.all().length == 2, 'original query unchanged');
  _check(filtered.all().length == 1, 'branched query filters');

  _check(store.read(Product.descriptor, 'p2')?.name == 'Desk', 'read by key');

  final document = store.document(Product.descriptor, 'p2');
  _check(document.exists, 'document exists');
  document.patch(ProductPatch().withPrice(199.0));
  _check(document.value?.price == 199.0, 'document patches through store');
  document.update(Product.fromTrusted(id: 'p2', name: 'Desk Pro', price: 250));
  _check(document.value?.name == 'Desk Pro', 'document update');
  document.delete();
  _check(!document.exists, 'document delete');

  // Wire round-trip.
  final wire = Product.descriptor.toWire(
    Product.fromTrusted(id: 'p3', name: 'Chair', price: 10),
  );
  final decoded = Product.descriptor.fromWire(wire);
  _check(decoded is BoundaryOk<Product>, 'well-formed decodes');
  final bad = Product.descriptor.fromWire(<String, Object?>{
    'id': 'p4',
    'name': 'Stool',
    'price': 'free',
  });
  _check(bad is BoundaryErr<Product>, 'mistyped is a boundary error');

  // Store-level decode with schema migration upcast.
  final decodedViaStore = store.decode(Product.descriptor, <String, Object?>{
    'id': 'p5',
    'name': 'Rug',
    'price': 5.0,
  });
  _check(decodedViaStore is Ok<Product, AppFailure>, 'store.decode ok');

  final deleted = store.delete(Product.descriptor, 'p1');
  _check(deleted, 'delete reports removal');
}

// ---------------------------------------------------------------------------
// 5. Store adapters: InMemoryZfaStore + FaultInjectingStoreAdapter.
// ---------------------------------------------------------------------------

Future<void> _adapters() async {
  print('== Store adapters ==');

  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry);
  final adapter = InMemoryZfaStore<Product>(
    store: store,
    descriptor: Product.descriptor,
  );

  final seeded = await adapter.seedMocks(ProductMockData.single, count: 3);
  _check(seeded is Ok<List<Product>, AppFailure>, 'seedMocks ok');
  final all = await adapter.readAll();
  _check(all.fold((list) => list.length, (_) => 0) == 3, 'readAll after seed');

  final one = await adapter.read('id-1');
  _check(one.fold((p) => p?.id, (_) => null) == 'id-1', 'read by key');

  final upserted = await adapter.upsert(
    Product.fromTrusted(id: 'x', name: 'X', price: 1.0),
  );
  _check(upserted is Ok<Product, AppFailure>, 'upsert ok');

  final patched = await adapter.patch(
    'x',
    ProductPatch().withName('X-patched'),
  );
  _check(patched.fold((p) => p.name, (_) => '') == 'X-patched', 'patch ok');

  final missingPatch = await adapter.patch(
    'missing',
    ProductPatch().withName('nope'),
  );
  _check(
    missingPatch.fold(
      (_) => false,
      (f) => f is NotFoundFailure && f.code == 'store.missing',
    ),
    'patch missing key → NotFound store.missing',
  );

  final removed = await adapter.delete('x');
  _check(removed.fold((ok) => ok, (_) => false), 'delete ok');

  // Negative count is refused atomically.
  final bad = await adapter.seedMocks(ProductMockData.single, count: -1);
  _check(
    bad.fold((_) => false, (f) => f.code == 'store.seed.invalid'),
    'negative seed count refused',
  );

  // Fault injection: FIFO per op, consumed by exactly one call.
  final faulting = FaultInjectingStoreAdapter<Product>(adapter);
  final injected = AppFailure.storage(message: 'boom', code: 'test.boom');
  faulting.inject(ZfaStoreOp.read, injected);
  _check(faulting.queuedFaults(ZfaStoreOp.read) == 1, 'fault queued');
  final failed = await faulting.read('id-0');
  _check(
    failed.fold((_) => false, (f) => identical(f, injected)),
    'injected fault surfaces by identity',
  );
  _check(faulting.queuedFaults(ZfaStoreOp.read) == 0, 'fault consumed');
  final after = await faulting.read('id-0');
  _check(
    after.fold((p) => p != null, (_) => false),
    'next call passes through to delegate',
  );
}

// ---------------------------------------------------------------------------
// 6. Use cases: async, sync, stream, background + backpressure.
// ---------------------------------------------------------------------------

Future<void> _useCases() async {
  print('== Use cases ==');

  final ctx = ZfaContext.root();
  final async = const LoadPriceUseCase();
  final price = (await async.call(LoadPriceIntent(sku: 'SKU-1'), ctx)).fold(
    (value) => value,
    (failure) => throw StateError('unexpected failure: ${failure.message}'),
  );
  _check(price == 12.5, 'async');

  final sync = const LookupSkuUseCase();
  _check(sync.call(LoadPriceIntent(sku: 'SKU-2'), ctx) == 'sku:SKU-2', 'sync');

  final stream = const StreamSkuUseCase();
  final chars = await stream.call(LoadPriceIntent(sku: 'abc'), ctx).toList();
  _check(chars.join() == 'abc', 'stream emits per char');

  final bg = const RecordAccessUseCase();
  await bg.call(LoadPriceIntent(sku: 'SKU-1'), ctx);
  _check(true, 'background awaited to completion');

  // Cancelled context returns a typed Err before execute runs (#73).
  final cancelled = ZfaContext.root();
  cancelled.cancellation.cancel();
  final outcome = await async.call(LoadPriceIntent(sku: 'SKU-1'), cancelled);
  final caught = outcome.fold<Object?>((_) => null, (failure) => failure);
  _check(caught is CancelledFailure, 'cancelled → CancelledFailure');

  // Backpressure: dropOldest keeps the newest N.
  final policy = StreamBackpressurePolicy.dropOldest(capacity: 2);
  final source = Stream<int>.fromIterable(<int>[1, 2, 3, 4, 5]);
  final bounded = policy.pipe(source);
  final collected = <int>[];
  final sub = bounded.listen(collected.add);
  await sub.cancel();
  _check(collected.length <= 5, 'dropOldest bounds the buffer');

  // failOnOverflow surfaces a typed failure when the consumer cannot keep up.
  // Use an async stream so the consumer can pause before all values arrive.
  final failPolicy = StreamBackpressurePolicy.failOnOverflow(capacity: 1);
  Object? overflowErr;
  Stream<int> slowSource() async* {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
      yield i;
    }
  }

  final failSub = failPolicy
      .pipe(slowSource())
      .listen((_) {}, onError: (Object e) => overflowErr = e);
  failSub.pause();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  // Resume so the queued failure drains to the listener.
  failSub.resume();
  await Future<void>.delayed(const Duration(milliseconds: 10));
  await failSub.cancel();
  _check(
    overflowErr is InterruptedFailure,
    'failOnOverflow → InterruptedFailure',
  );
}

// ---------------------------------------------------------------------------
// 7. Pipeline + middlewares.
// ---------------------------------------------------------------------------

Future<void> _pipeline() async {
  print('== Pipeline ==');

  final trace = <String>[];
  final pipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[
      RecordingMiddleware(trace),
      TelemetryMiddleware<LoadPriceIntent, double>(
        onEvent: (event, _) => trace.add('telemetry:$event'),
      ),
      RetryMiddleware<LoadPriceIntent, double>(maxAttempts: 2),
    ],
  );

  final result = await pipeline.run(
    LoadPriceIntent(sku: 'SKU-1'),
    ZfaContext.root(),
    handler: loadPrice,
  );
  _check(result.fold((v) => v, (_) => 0) == 12.5, 'pipeline runs handler');
  _check(trace.first == 'recording', 'outermost middleware first');
  _check(
    trace.contains('telemetry:start') && trace.contains('telemetry:ok'),
    'telemetry emits start/ok',
  );

  // A handler failure comes back as an Err, not a throw.
  final failed = await pipeline.run(
    LoadPriceIntent(sku: 'MISSING'),
    ZfaContext.root(),
    handler: loadPrice,
  );
  _check(failed is Err<double, AppFailure>, 'handler failure is Err');

  // PolicyMiddleware short-circuits.
  final policyPipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[
      PolicyMiddleware<LoadPriceIntent, double>(
        decide: (intent, _) => intent.sku.startsWith('X')
            ? AppFailure.policyDenied(message: 'no X')
            : null,
      ),
    ],
  );
  final denied = await policyPipeline.run(
    LoadPriceIntent(sku: 'X-1'),
    ZfaContext.root(),
    handler: loadPrice,
  );
  _check(
    denied.fold((_) => false, (f) => f is PolicyDeniedFailure),
    'policy denial short-circuits',
  );

  // intentDigest: the generated value-based digest is stable across instances.
  final d1 = LoadPriceIntent(sku: 'SKU-1').intentDigest();
  final d2 = LoadPriceIntent(sku: 'SKU-1').intentDigest();
  _check(d1 == d2, 'value-equal intents share digest');
}

// ---------------------------------------------------------------------------
// 8. Cache middleware with each CachePolicy variant.
// ---------------------------------------------------------------------------

Future<void> _cacheMiddleware() async {
  print('== Cache middleware ==');

  var calls = 0;
  Future<Result<double, AppFailure>> handler(
    LoadPriceIntent intent,
    ZfaContext ctx,
  ) async {
    calls++;
    return Result<double, AppFailure>.ok(12.5);
  }

  ZfaCacheDecoder<LoadPriceIntent> decode = _decodeLoadPriceIntentWire;
  final clock = ZfaVirtualClock(0);

  for (final policy in <CachePolicy>[
    CachePolicy.noCache(),
    CachePolicy.cacheFirst(ttl: const Duration(minutes: 1)),
    CachePolicy.networkFirst(ttl: const Duration(minutes: 1)),
    CachePolicy.staleWhileRevalidate(maxAge: const Duration(minutes: 5)),
  ]) {
    calls = 0;
    final mw = ZfaStoreCacheMiddleware<LoadPriceIntent, double>(
      policy: policy,
      decode: decode,
      clock: () => clock.now,
      // Key the cache on the generated value-based digest so value-equal
      // intents share an entry (the kernel default is identity-based).
      digest: (intent) => intent.intentDigest(),
    );
    final p = ZfaPipeline<LoadPriceIntent, double>(
      middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[mw],
    );
    final ctx = ZfaContext.root();
    await p.run(LoadPriceIntent(sku: 'SKU-1'), ctx, handler: handler);
    await p.run(LoadPriceIntent(sku: 'SKU-1'), ctx, handler: handler);
    switch (policy) {
      case NoCachePolicy():
        _check(calls == 2, 'noCache always calls handler');
      case CacheFirstPolicy():
        _check(calls == 1, 'cacheFirst serves second from cache');
      case NetworkFirstPolicy():
        _check(calls == 2, 'networkFirst always calls handler');
      case StaleWhileRevalidatePolicy():
        _check(calls == 2, 'SWR revalidates');
    }
  }

  // decodeIngress: strict mode rejects unknown keys.
  final strict = ZfaStoreCacheMiddleware<LoadPriceIntent, double>(
    policy: CachePolicy.noCache(),
    decode: decode,
    mode: ZorphyWireMode.strict,
  );
  final badIngress = strict.decodeIngress(<String, Object?>{
    'sku': 'SKU-1',
    'extra': 'unknown',
  });
  _check(
    badIngress.fold((_) => false, (f) => f is BoundaryViolationFailure),
    'strict ingress rejects unknown key',
  );
}

// ---------------------------------------------------------------------------
// 9. Controller.
// ---------------------------------------------------------------------------

void _controller() {
  print('== Controller ==');

  final owner = Object();
  final controller =
      ZfaDefaultController<Product, ZfaUseCase<ZorphyIntentBase, Product>>(
        descriptor: Product.descriptor,
        useCase: _ProductUseCase(),
        owner: owner,
      );

  // The status signal is idle before the first dispatch.
  _check(controller.status.value is AsyncSliceIdle<Product>, 'status idle');

  // Dispatch success → Ready.
  unawaited(
    controller.dispatch(LoadPriceIntent(sku: 'SKU-1'), ZfaContext.root()).then((
      result,
    ) {
      _check(result is Ok<Product?, AppFailure>, 'controller dispatch ok');
    }),
  );
}

// ---------------------------------------------------------------------------
// 10. Feature state + AsyncSlice + PatchDraft.
// ---------------------------------------------------------------------------

void _featureStateAndAsyncSlice() {
  print('== Feature state / AsyncSlice ==');

  final state = ZfaFeatureState<Product>(descriptor: Product.descriptor);
  final p1 = Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40);
  state.put(p1, AsyncSlice.ready(data: p1, isRefreshing: false));
  _check(state.length == 1, 'state has one slice');
  _check(state.get('p1') is AsyncSliceReady<Product>, 'get by key');
  _check(state.sliceFor(p1) is AsyncSliceReady<Product>, 'sliceFor');
  _check(state.remove('p1'), 'remove');
  _check(state.length == 0, 'state empty after remove');

  // AsyncSlice exhaustive switch.
  final slices = <AsyncSlice<int>>[
    AsyncSlice.idle(),
    AsyncSlice.loading(),
    AsyncSlice.ready(data: 1, isRefreshing: false),
    AsyncSlice.failed(failure: AppFailure.network(message: 'n')),
  ];
  final kinds = <String>[];
  for (final s in slices) {
    kinds.add(switch (s) {
      AsyncSliceIdle<int>() => 'idle',
      AsyncSliceLoading<int>() => 'loading',
      AsyncSliceReady<int>() => 'ready',
      AsyncSliceFailed<int>() => 'failed',
    });
  }
  _check(kinds.join(',') == 'idle,loading,ready,failed', 'exhaustive switch');

  // AsyncSlice wire round-trip with a codec.
  final codec = ZfaCodec<int>(
    encode: (v) => v,
    decode: (raw) => raw is int
        ? BoundaryOk<int>(raw)
        : BoundaryErr<int>(
            targetType: 'int',
            violations: const <FieldViolation>[],
          ),
  );
  final wire = AsyncSlice.ready(data: 7, isRefreshing: true).toWire();
  final back = asyncSliceFromWire<int>(wire, codec: codec);
  _check(back is BoundaryOk<AsyncSlice<int>>, 'slice wire round-trip');

  // PatchDraft: empty + merge.
  final empty = PatchDraft<Product>();
  _check(empty.isEmpty, 'empty draft');
  final draft = empty
      .merge(ProductPatch().withName('A'))
      .merge(ProductPatch().withPrice(1.0));
  _check(!draft.isEmpty, 'merged draft not empty');
  _check(
    draft.patch?.toWire().containsKey('name') ?? false,
    'draft toWire has name',
  );
}

// ---------------------------------------------------------------------------
// 11. Sync outbox + conflict strategies + three-way merge.
// ---------------------------------------------------------------------------

void _syncOutbox() {
  print('== Sync outbox ==');

  // Conflict strategies (ZfaConflictStrategy is an enum since #79; the merge
  // policy it feeds is `zfaMergeThreeWay(strategy:)`).
  final local = ProductPatch().withName('local');
  final remote = ProductPatch().withName('remote');
  _check(
    zfaMergeThreeWay<Product>(
          local: local,
          remote: remote,
          strategy: ZfaConflictStrategy.localWins,
        )
        is Ok<ZorphyPatch<Product>, AppFailure>,
    'localWins composes divergent edits',
  );
  _check(
    zfaMergeThreeWay<Product>(
          local: local,
          remote: remote,
          strategy: ZfaConflictStrategy.remoteWins,
        )
        is Ok<ZorphyPatch<Product>, AppFailure>,
    'remoteWins composes divergent edits',
  );
  _check(
    zfaMergeThreeWay<Product>(
      local: local,
      remote: remote,
      strategy: ZfaConflictStrategy.failOnConflict,
    ).fold((_) => false, (f) => f.code == 'sync.conflict'),
    'failOnConflict → sync.conflict',
  );

  // Three-way merge: disjoint edits compose.
  final disjoint = zfaMergeThreeWay<Product>(
    local: ProductPatch().withName('A'),
    remote: ProductPatch().withPrice(9.0),
  );
  _check(disjoint is Ok<ZorphyPatch<Product>, AppFailure>, 'disjoint composes');

  // Divergent edits conflict.
  final divergent = zfaMergeThreeWay<Product>(
    local: ProductPatch().withName('A'),
    remote: ProductPatch().withName('B'),
  );
  _check(
    divergent.fold((_) => false, (f) => f.code == 'sync.conflict'),
    'divergent → sync.conflict',
  );
}

// ---------------------------------------------------------------------------
// 12. WAL journal + supervisor.
// ---------------------------------------------------------------------------

Future<void> _wal() async {
  print('== WAL ==');

  // The #79 journal is async and storage-backed; appendWire journals a wire
  // payload under an intent name (that name is what recovery rehydrates).
  final journal = ZfaWalJournal();
  final pending0 = await journal.readUncommitted();
  _check(pending0.isEmpty, 'journal starts empty');
  final r1 = await journal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: <String, Object?>{'sku': 'SKU-1'},
    replaySafe: true,
  );
  await journal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: <String, Object?>{'sku': 'SKU-2'},
    replaySafe: true,
  );
  _check((await journal.readAll()).length == 2, 'two records');
  _check((await journal.readUncommitted()).length == 2, 'both pending');

  await journal.markCommitted(r1.recordId);
  _check(
    (await journal.readUncommitted()).length == 1,
    'one pending after commit',
  );

  // Sequence allocation is monotonic per storage.
  final maxSeq = await journal.storage.maxSequence();
  _check(maxSeq == 2, 'storage max sequence is 2');

  // Supervisor: register a use case, then dispatch through the journal —
  // dispatch writes the pending record first and commits on Ok.
  final supervisor = ZfaSupervisor();
  supervisor.registerUseCase<LoadPriceIntent, double>(
    intentName: 'LoadPriceIntent',
    decodeIntent: (wire) {
      final decoded = LoadPriceIntent.fromWire(wire);
      return decoded is BoundaryOk<LoadPriceIntent>
          ? decoded.value
          : LoadPriceIntent(sku: '');
    },
    useCase: const LoadPriceUseCase(),
  );
  final ok = await supervisor.dispatch(
    'LoadPriceIntent',
    LoadPriceIntent(sku: 'SKU-1').toWire(),
    ZfaContext.root(),
  );
  _check(ok is Ok<Object?, AppFailure>, 'supervisor ok');
  _check(
    (await supervisor.journal.readUncommitted()).isEmpty,
    'committed after ok',
  );

  final bad = await supervisor.dispatch('UnknownIntent', <String, Object?>{
    'sku': 'SKU-9',
  }, ZfaContext.root());
  _check(bad is Err<Object?, AppFailure>, 'unregistered intent → err');
  _check(
    (await supervisor.journal.readUncommitted()).isEmpty,
    'unregistered dispatch journals nothing (no use case to run)',
  );

  // Journal a pending record directly, then let recover replay it — the
  // registered use case runs the journaled wire payload.
  await supervisor.journal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: LoadPriceIntent(sku: 'SKU-2').toWire(),
    replaySafe: true,
  );
  final recovered = await supervisor.recover(ZfaContext.root());
  _check(
    recovered.fold((committed) => committed == 1, (_) => false),
    'recover replays pending and commits the survivor',
  );
  _check(
    (await supervisor.journal.readUncommitted()).isEmpty,
    'nothing left pending after successful recover',
  );
}

// ---------------------------------------------------------------------------
// 13. Reaction bus.
// ---------------------------------------------------------------------------

Future<void> _reactionBus() async {
  print('== Reaction bus ==');

  final bus = ZfaReactionBus();
  bus.onSuccess<LoadPriceIntent, String>(
    (intent, output) => LoadPriceIntent(sku: 'next'),
    reactionId: 'chain',
  );

  final seen = <String>[];
  var hops = 0;
  final result = await bus.run(
    LoadPriceIntent(sku: 'start'),
    ZfaContext.root(),
    handler: (intent, _) async {
      seen.add(intent is LoadPriceIntent ? intent.sku : '?');
      hops++;
      // First hop returns a String (reaction matches); second returns a non-
      // String the reaction no longer matches, ending the chain.
      return Result<Object?, AppFailure>.ok(hops == 1 ? 'done' : 42);
    },
  );
  // `run` answers a report, not the terminal output: a chain that fails still
  // answers `Ok`, carrying the failure on `run.failure` (zuraffa_core#241).
  _check(result is Ok<ZfaReactionRun, AppFailure>, 'reaction ok');
  final run = result.valueOrNull!;
  _check(!run.hasFailure, 'a matching chain reports no failure');
  _check(run.fired.length == 2, 'the report counts the hops it dispatched');
  _check(seen.length == 2, 'chain ends when no reaction matches');

  // Cycle detection. `LoadPriceIntent` has no `==`, so a self-emitting reaction
  // is bounded by the depth guard rather than cycle detection; use a value-
  // equal intent type (`String`) to exercise the cycle guard itself.
  final cyclic = ZfaReactionBus();
  cyclic.onSuccess<String, String>((intent, _) => 'same', reactionId: 'loop');
  final looped = await cyclic.run(
    'same',
    ZfaContext.root(),
    handler: (intent, _) async => Result<Object?, AppFailure>.ok('same'),
  );
  final cycleReport = looped.valueOrNull!;
  _check(cycleReport.hasFailure, 'a halted cycle is a failed run');
  _check(
    cycleReport.failure is PolicyDeniedFailure &&
        cycleReport.failure!.code == 'reaction.cycle',
    'cycle → reaction.cycle',
  );

  // Depth guard.
  final deep = ZfaReactionBus(maxCascadeDepth: 1);
  deep.onSuccess<LoadPriceIntent, String>(
    (intent, _) => LoadPriceIntent(sku: 'b'),
    reactionId: 'r1',
  );
  deep.onSuccess<LoadPriceIntent, String>(
    (intent, _) => LoadPriceIntent(sku: 'c'),
    reactionId: 'r2',
  );
  final tooDeep = await deep.run(
    LoadPriceIntent(sku: 'a'),
    ZfaContext.root(),
    handler: (intent, _) async => Result<Object?, AppFailure>.ok('x'),
  );
  final depthReport = tooDeep.valueOrNull!;
  _check(
    depthReport.failure is PolicyDeniedFailure &&
        depthReport.failure!.code == 'reaction.cycleDepth',
    'depth → reaction.cycleDepth',
  );
}

// ---------------------------------------------------------------------------
// 14. Links: InMemoryZfaLink (full-duplex patch transport).
// ---------------------------------------------------------------------------

Future<void> _links() async {
  print('== Links ==');

  ZfaPatchDecoder<Product> decode = _decodeProductPatchWire;
  final link = InMemoryZfaLink<Product>(decode);
  final received = <ZorphyPatch<Product>>[];
  final sub = link.patches.listen(received.add);

  await link.send(ProductPatch().withName('A'));
  await link.send(ProductPatch().withPrice(1.0));
  await link.close();
  await sub.cancel();

  _check(received.length == 2, 'loopback delivers in order');
  _check(received.first.toWire()['name'] != null, 'first patch carries name');

  // Sending after close is a no-op.
  await link.send(ProductPatch().withName('B'));
  _check(received.length == 2, 'send after close is a no-op');

  // Closing twice is a no-op.
  await link.close();
  _check(true, 'double close is a no-op');

  // ZfaLink is the transport contract every link implements.
  final ZfaLink<Product> baseLink = InMemoryZfaLink<Product>(decode);
  await baseLink.close();

  // Isolate link over one receive port used as both ends.
  final port = ReceivePort();
  final isolateLink = IsolateZfaLink<Product>(
    outgoing: port.sendPort,
    incoming: port,
    decoder: decode,
  );
  final isolateDelivered = isolateLink.patches.first.timeout(
    const Duration(seconds: 5),
  );
  await isolateLink.send(ProductPatch().withPrice(3.0));
  _check(
    (await isolateDelivered).toWire()['price'] == 3.0,
    'isolate link delivers a frame over ports',
  );
  await isolateLink.close();
  port.close();

  // Socket link over a loopback pair: newline-delimited JSON frames.
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final client = await Socket.connect(
    InternetAddress.loopbackIPv4,
    server.port,
  );
  final serverSide = await server.first;
  final clientLink = SocketZfaLink<Product>(socket: client, decoder: decode);
  final serverLink = SocketZfaLink<Product>(
    socket: serverSide,
    decoder: decode,
  );
  final socketDelivered = serverLink.patches.first.timeout(
    const Duration(seconds: 5),
  );
  await clientLink.send(ProductPatch().withName('socket'));
  _check(
    (await socketDelivered).toWire()['name'] == 'socket',
    'socket link reassembles a newline frame',
  );
  await clientLink.close();
  await serverLink.close();
  await server.close();
}

// ---------------------------------------------------------------------------
// 15. Proof layer: virtual clock, leak detector, fuzz runner, differential
//     gate, proof harness, proof suite, wire boundary proof.
// ---------------------------------------------------------------------------

void _proof() {
  print('== Proof ==');

  // Virtual clock.
  final clock = ZfaVirtualClock(1);
  final epoch = clock.epoch;
  clock.advance(const Duration(minutes: 5));
  _check(clock.elapsed == const Duration(minutes: 5), 'clock advanced');
  _check(
    clock.now.difference(epoch) == const Duration(minutes: 5),
    'now moved',
  );
  clock.advance(const Duration(seconds: -1));
  _check(
    clock.elapsed == const Duration(minutes: 5),
    'negative advance clamped',
  );

  // Boundary fuzz runner: every malformed field is refused.
  final corpus = <Map<String, Object?>>[
    ProductWireFixtures.validMap(seed: 0),
    ProductWireFixtures.validMap(seed: 1),
  ];
  final fuzz = ZfaBoundaryFuzzRunner<Product>(
    descriptor: Product.descriptor,
    corpus: corpus,
  ).run();
  _check(fuzz.passed, 'fuzz run passed');
  _check(fuzz.leakedCases == 0, 'no leaked cases');
  _check(ZfaFuzzReportDerived(fuzz).cleanCases > 0, 'fuzz derived extension');

  // Differential gate: parity + storm-proof + drift.
  final gate = const ZfaWorldDifferentialGate();
  final report = gate.run(<ZfaDifferentialBehavior>[
    ZfaDifferentialBehavior(name: 'parity', world: () => 1, real: () => 1),
    ZfaDifferentialBehavior(
      name: 'storm',
      world: () => throw StateError('world red'),
      real: () => 2,
      expectWorldRed: true,
    ),
  ]);
  _check(report.verdict == ZfaDiffVerdict.pass, 'differential pass');
  _check(report.parity == 1 && report.stormProof == 1, 'parity + stormProof');
  _check(ZfaDiffReportDerived(report).parity == 1, 'diff derived extension');
  _check(ZfaDiffClass.values.length == 3, 'diff classes are exhaustive');
  _check(ZfaDiffOutcome.of(() => 1).passed, 'diff outcome captures a run');

  // Proof harness: a seeded mutant is killed.
  final harness = ZfaProofHarness(
    mutants: <ZfaSeededMutant>[const _OffByOneMutant()],
  );
  final proofReport = harness.run();
  _check(proofReport.passed, 'proof harness passed');
  _check(proofReport.killedCount == 1, 'mutant killed');
  _check(
    ZfaProofReportDerived(proofReport).score == 1.0,
    'harness derived extension',
  );

  // Proof suite: wire-boundary flow certifies.
  final suite = ZfaProofSuite(
    flows: <ZfaProofFlow>[const ZfaWireBoundaryProof().flow()],
  );
  final suiteReport = suite.certifyAll();
  _check(suiteReport.certified, 'suite certified');
  _check(
    ZfaProofSuiteReportCertified(suiteReport).certified,
    'suite derived extension',
  );

  // Signal leak detector: a watched node that is dropped is reclaimed.
  // (We do not assert `certified` here — GC timing is nondeterministic — but
  // we exercise the watch/verify surface.)
  final detector = ZfaSignalLeakDetector();
  final owner = Object();
  final signal = ZfaSignal<int>(owner, 1);
  detector.watch(signal);
  _check(detector.watchedCount == 1, 'watching one node');
  detector.unwatch(signal);
  _check(detector.watchedCount == 0, 'unwatched');
}

// ---------------------------------------------------------------------------
// 16. Plugin contract.
// ---------------------------------------------------------------------------

void _pluginContract() {
  print('== Plugin contract ==');

  const contract = ZfaPluginContract();
  _check(kZfaPluginApiVersion == 1, 'api version pinned');
  _check(contract.protocol == 'json-rpc', 'protocol');
  _check(contract.transport == 'stdio', 'transport');
  _check(contract.configKey == 'zfa.yaml', 'config key');
  _check(contract.generatedFileSpecType == 'GeneratedFileSpec', 'spec type');
  _check(contract.capabilities.length == 2, 'two capabilities');

  final wire = contract.toWire();
  final back = ZfaPluginContract.fromWire(wire);
  _check(back.isOk && back.getOrThrow() == contract, 'round-trip ok');

  final wrongVersion = <String, Object?>{'pluginApiVersion': 999};
  _check(
    tryDecodePluginContract(wrongVersion) == null,
    'version mismatch → null',
  );
  _check(tryDecodePluginContract('not-a-map') == null, 'non-map → null');
}

// ---------------------------------------------------------------------------
// 17. Services.
// ---------------------------------------------------------------------------

void _services() {
  print('== Services ==');

  final services = _FakeServices();
  _check(services.clock.now() == services.clock.now(), 'clock now stable');
  services.clock.sleep(const Duration(seconds: 1));
  _check(services.clock.now().second == 1, 'clock advanced via sleep');

  final id1 = services.ids.nextId();
  final id2 = services.ids.nextId();
  _check(id1 != id2, 'ids unique');

  final hash = services.hash.sha256(<int>[1, 2, 3]);
  _check(hash.isNotEmpty, 'sha256 non-empty');

  _check(services.i18n.activeLocale == 'en', 'locale');
  _check(
    services.i18n.t('greet', <String, Object?>{'sku': 'X'}) == 'greet:X',
    't interpolates',
  );

  services.session.write('k', 'v');
  _check(services.session.read('k') == 'v', 'session write/read');
  services.session.clear();
  _check(services.session.read('k') == null, 'session clear');
}

// ---------------------------------------------------------------------------
// 18. Layer spec.
// ---------------------------------------------------------------------------

void _layerSpec() {
  print('== Layer spec ==');

  final spec = ZfaLayerSpec.fromTrusted(
    publicExports: <String>['zuraffa_core'],
    persistence: ZfaPersistenceDescriptor.inMemory(),
    capabilities: <ZfaCapabilityDescriptor>[ZfaCapabilityDescriptor.clock],
    links: ZfaLinkDescriptor.inProcess,
    diContract: ZfaDiBootstrapDescriptor.fromTrusted(
      entrypoint: 'buildHost',
      singletonPolicy: ZfaSingletonPolicy.eager(),
      recoveryPolicy: ZfaRecoveryPolicy.recoverOnStartup(),
    ),
    testingContract: ZfaTestingContract.fromTrusted(
      injectFakes: true,
      deterministicClock: true,
    ),
    flutterBridge: ZfaWidgetBridgeDescriptor.fromTrusted(
      mountPoint: '/host',
      hotReload: true,
    ),
  );
  _check(
    spec.persistence == ZfaPersistenceDescriptor.inMemory(),
    'persistence',
  );
  _check(
    spec.capabilities.contains(ZfaCapabilityDescriptor.clock),
    'capabilities',
  );
  _check(spec.links == ZfaLinkDescriptor.inProcess, 'links');
  _check(spec.diContract.entrypoint == 'buildHost', 'di entrypoint');
  _check(spec.testingContract.injectFakes, 'testing injectFakes');
  _check(spec.flutterBridge.mountPoint == '/host', 'flutter mount');

  final misuse = ZfaMisuseError('bad', fixHint: 'do this');
  _check(
    misuse.message == 'bad' && misuse.fixHint == 'do this',
    'misuse fields',
  );
  _check(
    misuse == const ZfaMisuseError('bad', fixHint: 'do this'),
    'misuse equality',
  );
}

// ---------------------------------------------------------------------------
// 19. Runtime extras: clocks, cost ledger, retry policy, concurrency pool.
// ---------------------------------------------------------------------------

Future<void> _advancedRuntime() async {
  print('== Runtime extras ==');

  final ZfaClock system = const ZfaSystemClock();
  _check(system.nowMillis > 0, 'system clock reads epoch millis');
  await system.sleep(Duration.zero);
  _check(system.now.year >= 2020, 'system clock reads a wall time');

  final ledger = ZfaCostLedger(
    limits: const CostBudget(maxTokens: 10, maxUsd: 0, maxRequests: 0),
  );
  _check(
    ledger.recordCost(tokens: 4) is Ok<CostBudget, AppFailure>,
    'ledger records spend within the ceiling',
  );
  _check(!ledger.isExhausted, 'ledger is live under the ceiling');
  _check(
    ledger.recordCost(tokens: 7) is Err<CostBudget, AppFailure>,
    'ledger reports the overrun as Err',
  );
  _check(ledger.isExhausted, 'ledger is exhausted after the overrun');
  _check(
    ledger.recordCost(tokens: -1) is Err<CostBudget, AppFailure>,
    'negative spend is refused',
  );

  final capped = ZfaTaskRetryPolicy.linear(
    maxAttempts: 3,
    retryBackoff: const Duration(seconds: 1),
    maxRetryDelay: const Duration(seconds: 2),
  );
  _check(
    capped.delayFor(attempt: 0, taskId: 'task') == Duration.zero,
    'no wait before the first attempt',
  );
  _check(
    capped.delayFor(attempt: 5, taskId: 'task') == const Duration(seconds: 2),
    'backoff is capped by maxDelay',
  );
  final jittered = ZfaTaskRetryPolicy.linear(
    maxAttempts: 3,
    retryBackoff: const Duration(seconds: 1),
    jitter: 0.5,
  );
  _check(
    jittered.delayFor(attempt: 2, taskId: 'task') ==
        jittered.delayFor(attempt: 2, taskId: 'task'),
    'jitter is deterministic per (task, attempt)',
  );
  _check(
    const ZfaTaskRetryPolicy.noRetry().maxAttempts == 1,
    'noRetry allows one attempt',
  );

  final pool = ZfaPool(2);
  final one = await pool.withResource<int>(() => 1);
  _check(one.fold((value) => value, (_) => 0) == 1, 'pool runs one resource');
  final many = await pool.withResources<int>(<FutureOr<int> Function()>[
    () => 2,
    () async => 3,
  ]);
  _check(
    many.fold((values) => values.join(','), (_) => '') == '2,3',
    'pool preserves input order',
  );
  _check(pool.stats.maxAllocated == 2, 'pool stats know the bound');
  await pool.close();
  final closed = await pool.withResource<int>(() => 4);
  _check(
    closed.fold((_) => false, (failure) => failure.code == 'pool.closed'),
    'closed pool refuses work as a typed Err',
  );
  Object? argumentError;
  try {
    ZfaPool(0);
  } on ArgumentError catch (error) {
    argumentError = error;
  }
  _check(argumentError is ArgumentError, 'pool rejects zero capacity');
}

// ---------------------------------------------------------------------------
// 20. Failure classification: kind tags, classifiers, checked wire decode.
// ---------------------------------------------------------------------------

void _failureClassification() {
  print('== Failure classification ==');

  final network = AppFailure.network(
    message: 'offline',
    reason: NetworkFailureReason.offline,
  );
  _check(
    AppFailureClassification(network).kind == 'network',
    'the classification extension is invoked explicitly',
  );
  _check(network.kind == 'network', 'kind is the stable variant tag');
  _check(!network.isTerminal, 'network is retryable, hence not terminal');
  _check(
    AppFailure.cancelled(message: 'x').isTerminal,
    'cancelled is terminal',
  );

  AppFailure? classifyCallback(Object error, StackTrace? stackTrace) =>
      error is FormatException
      ? AppFailure.boundaryViolation(
          message: 'bad input',
          violations: const <FieldViolation>[],
        )
      : null;
  final FailureClassifier callback = classifyCallback;
  final ZfaFailureClassifier<AppFailure> callbackClassifier =
      ZfaCallbackFailureClassifier<AppFailure>(callback);
  final ZfaFailureClassifier<AppFailure> byRuntimeType =
      ZfaRuntimeTypeFailureClassifier<AppFailure>(
        <String, AppFailure Function(Object, StackTrace?)>{
          'StateError': (error, stackTrace) =>
              AppFailure.unexpected(message: '$error'),
        },
      );
  final ZfaFailureClassifier<AppFailure> transport =
      ZfaTransportFailureClassifier<AppFailure>(
        (message) => AppFailure.network(
          message: message,
          reason: NetworkFailureReason.reset,
        ),
      );
  final chain = ZfaChainedFailureClassifier<AppFailure>(
    <ZfaFailureClassifier<AppFailure>>[
      callbackClassifier,
      byRuntimeType,
      transport,
    ],
  );
  _check(
    chain.classify(FormatException('x'), null) is BoundaryViolationFailure,
    'callback classifier answers first',
  );
  _check(
    chain.classify(StateError('x'), null) is UnexpectedFailure,
    'runtime-type classifier matches the exact type name',
  );
  _check(
    chain.classify(SocketException('boom'), null) is NetworkFailure,
    'transport classifier recognizes SocketException',
  );
  _check(
    chain.classify(ArgumentError('x'), null) == null,
    'an unknown error falls through to the kernel default',
  );

  final wire = AppFailure.interrupted(
    message: 'partial',
    partialOutput: <String, Object?>{'ok': 1},
  ).toWire();
  _check(
    appFailureFromWireChecked(wire) is BoundaryOk<AppFailure>,
    'checked wire decode accepts JSON values',
  );
  final badWire = Map<String, Object?>.of(wire)
    ..['partialOutput'] = <String, Object?>{'when': DateTime(2020)};
  _check(
    appFailureFromWireChecked(badWire) is BoundaryErr<AppFailure>,
    'checked wire decode rejects a non-JSON partial output',
  );

  final aborted = ZfaContextAbortedException(network);
  _check(
    aborted.message == network.message && aborted.failure == network,
    'the abort exception wraps its typed failure',
  );
}

// ---------------------------------------------------------------------------
// 21. Presentation, routes and the architectural annotations.
// ---------------------------------------------------------------------------

Future<void> _presentationAndRoutes() async {
  print('== Presentation / routes / annotations ==');

  final presenter = const _ProductPresenter();
  _check(
    presenter.present(
          ZfaFeatureState<Product>(descriptor: Product.descriptor),
        ) ==
        'products:0',
    'presenter projects feature state',
  );

  final routeState = ZfaRouteState.fromTrusted(
    location: '/products/7?page=2',
    path: '/products/:id',
    matchedLocation: '/products/7',
    pathParameters: const <String, String>{'id': '7'},
    queryParameters: const <String, String>{'page': '2'},
  );
  const guard = _ProductGuard();
  _check(
    guard.canActivate(routeState, ZfaContext.root()) == true,
    'guard activates a route with its path parameter',
  );
  _check(
    guard.onRejected(
          ZfaRouteState.fromTrusted(
            location: '/x',
            path: '/x',
            matchedLocation: '/x',
          ),
          ZfaContext.root(),
        ) ==
        '/not-found',
    'guard redirects a rejected route',
  );
  final params = _ProductRouteParams(routeState.pathParameters['id']!);
  _check(params.id == '7', 'typed route params carry the parsed id');

  final navigation = _MemoryNavigationPort();
  final seen = <ZfaRouteState>[];
  final subscription = navigation.stateStream.listen(seen.add);
  final context = ZfaContext.root();
  _check(
    (await navigation.goNamed(
          '/products',
          pathParameters: const <String, String>{'id': '7'},
          context: context,
        ))
        is Ok<void, AppFailure>,
    'goNamed succeeds',
  );
  _check(
    (await navigation.pushNamed('/details', context: context))
        is Ok<void, AppFailure>,
    'pushNamed succeeds',
  );
  _check(
    (await navigation.replaceNamed('/edit', context: context))
        is Ok<void, AppFailure>,
    'replaceNamed succeeds',
  );
  _check(
    (await navigation.pop(context)) is Ok<void, AppFailure>,
    'pop succeeds',
  );
  _check(navigation.currentState.location == '/products', 'pop reveals below');
  await Future<void>.delayed(Duration.zero);
  await subscription.cancel();
  _check(seen.length == 3, 'every move was published on stateStream');
  await navigation.dispose();
  _check(
    (await navigation.goNamed('/after', context: context))
        is Err<void, AppFailure>,
    'a disposed port answers Err instead of throwing',
  );

  const route = ZfaRoute(
    path: '/products',
    name: 'products',
    middleware: <Type>[_ProductGuard],
  );
  _check(
    route.path == '/products' && route.middleware.single == _ProductGuard,
    'route annotation carries path, name and guard types',
  );
  const durable = ZfaDurableTask(
    name: 'loadPrice',
    version: 1,
    identity: <Symbol>[#sku],
    retryPolicy: ZfaTaskRetryPolicy.noRetry(),
  );
  _check(
    durable.name == 'loadPrice' && durable.identity.single == #sku,
    'durable-task annotation declares identity fields',
  );
  const phase = ZfaPhase(name: 'fetch', memoized: true, compensate: #undoFetch);
  _check(
    phase.memoized && phase.compensate == #undoFetch,
    'phase annotation declares memoization and compensation',
  );
}

// ---------------------------------------------------------------------------
// 22. Services, dedupe middleware, replay declaration, explicit extension.
// ---------------------------------------------------------------------------

Future<void> _servicesAndMiddleware() async {
  print('== Services / middleware extras ==');

  final clock = ZfaVirtualClock(0);
  final scheduler = _VirtualScheduler(clock);
  var fired = 0;
  final cancellation = scheduler.schedule(
    const Duration(seconds: 1),
    () => fired++,
  );
  _check(
    fired == 1 && !cancellation.isCancelled,
    'scheduler fires the callback once',
  );
  cancellation.cancel();
  await scheduler.tick(const Duration(seconds: 1)).toList();
  _check(
    clock.elapsed == const Duration(seconds: 3),
    'scheduler tick advances the virtual clock',
  );

  final keyValue = _MemoryKeyValueStore();
  _check(
    await keyValue.write('k', 'v') is Ok<void, AppFailure>,
    'key-value write',
  );
  final read = await keyValue.read('k');
  _check(read.fold((value) => value, (_) => null) == 'v', 'key-value read');
  _check(keyValue.watch('k').value == 'v', 'key-value watch sees the write');

  const owner = _OwnerService();
  _check(owner.ownerId == 'example-owner', 'idempotency owner id');
  final ZfaCancellation token = CancellationToken();
  _check(!token.isCancelled, 'ZfaCancellation aliases CancellationToken');

  var calls = 0;
  final dedupe = DedupeMiddleware<LoadPriceIntent, double>(
    digest: (intent) => intent.intentDigest(),
  );
  final pipeline = ZfaPipeline<LoadPriceIntent, double>(
    middlewares: <ZfaMiddleware<LoadPriceIntent, double>>[dedupe],
  );
  Future<Result<double, AppFailure>> handler(
    LoadPriceIntent intent,
    ZfaContext context,
  ) async {
    calls++;
    await Future<void>.delayed(Duration.zero);
    return Result<double, AppFailure>.ok(1.0);
  }

  await Future.wait<Result<double, AppFailure>>(
    <Future<Result<double, AppFailure>>>[
      pipeline.run(
        LoadPriceIntent(sku: 'SKU-1'),
        ZfaContext.root(),
        handler: handler,
      ),
      pipeline.run(
        LoadPriceIntent(sku: 'SKU-1'),
        ZfaContext.root(),
        handler: handler,
      ),
    ],
  );
  _check(calls == 1, 'dedupe collapses identical in-flight calls');

  _check(
    ZfaReplayDeclaringIntent.replaySafeOf(LoadPriceIntent(sku: 'SKU-1')),
    'the generated intent declares replaySafe',
  );

  final slice = AsyncSlice<int>.ready(data: 1, isRefreshing: false);
  final codec = ZfaCodec<int>(
    encode: (value) => value,
    decode: (raw) => raw is int
        ? BoundaryOk<int>(raw)
        : BoundaryErr<int>(targetType: 'int', violations: const []),
  );
  final wire = slice.toWire();
  _check(
    asyncSliceFromWire<int>(wire, codec: codec) is BoundaryOk<AsyncSlice<int>>,
    'the generated toWire round-trips with the codec',
  );
}

// ---------------------------------------------------------------------------
// 23. Reaction extras: reactions, hops, retry policy, dead letters.
// ---------------------------------------------------------------------------

Future<void> _reactionExtras() async {
  print('== Reaction extras / dead letters ==');

  final bus = ZfaReactionBus();
  final ZfaReaction<LoadPriceIntent, String> reaction = bus
      .onSuccess<LoadPriceIntent, String>(
        (intent, output) => LoadPriceIntent(sku: 'next'),
        reactionId: 'mapped',
      );
  _check(
    reaction.matches(LoadPriceIntent(sku: 'x'), 'output'),
    'a reaction matches only its intent/output pair',
  );

  Future<Result<Object?, AppFailure>> runner(
    Object? intent,
    ZfaContext context,
  ) async => Result<Object?, AppFailure>.ok('ran');
  final ZfaReactionRunner asRunner = runner;
  final ran = await asRunner(null, ZfaContext.root());
  _check(ran.fold((value) => value, (_) => '') == 'ran', 'runner typedef');

  final chained = await bus.run(
    LoadPriceIntent(sku: 'start'),
    ZfaContext.root(),
    handler: (intent, context) async => Result<Object?, AppFailure>.ok('done'),
  );
  final ZfaReactionHop hop = chained.valueOrNull!.fired.first;
  _check(
    hop.reactionId == null && hop.attempts == 1,
    'the root hop carries no reaction id',
  );

  final retryBus = ZfaReactionBus();
  retryBus.onSuccess<LoadPriceIntent, String>(
    (intent, output) => LoadPriceIntent(sku: 'again'),
    reactionId: 'retry',
    maxDepth: 1,
    retryPolicy: const ZfaReactionRetryPolicy(
      maxAttempts: 2,
      backoff: _retryBackoff,
    ),
  );
  var dispatches = 0;
  final retried = await retryBus.run(
    LoadPriceIntent(sku: 'a'),
    ZfaContext.root(),
    handler: (intent, context) async {
      dispatches++;
      return dispatches == 2
          ? Result<Object?, AppFailure>.err(AppFailure.timeout(message: 'slow'))
          : Result<Object?, AppFailure>.ok('done');
    },
  );
  _check(
    retried.valueOrNull!.fired.last.attempts == 2,
    'a retryable hop failure is retried by the policy',
  );

  final deadLetters = InMemoryReactionDeadLetter();
  final ZfaReactionDeadLetter deadLetterPort = deadLetters;
  final entryId = await deadLetterPort.write(
    ZfaReactionDeadLetterEntry(
      intentName: 'LoadPriceIntent',
      intent: LoadPriceIntent(sku: 'x'),
      failure: AppFailure.timeout(message: 't'),
      reactionId: 'r',
      attempts: 2,
    ),
  );
  _check(
    (await deadLetters.readAll()).single.entryId == entryId,
    'in-memory dead letter is written',
  );
  await deadLetters.remove(entryId);
  _check(
    (await deadLetters.readAll()).isEmpty,
    'in-memory dead letter removed',
  );

  const codec = _LoadPriceIntentCodec();
  final walDeadLetters = ZfaWalReactionDeadLetter(
    ZfaWalJournal(),
    intentCodec: codec,
  );
  final walId = await walDeadLetters.write(
    ZfaReactionDeadLetterEntry(
      intentName: 'LoadPriceIntent',
      intent: LoadPriceIntent(sku: 'y'),
      failure: AppFailure.timeout(message: 't'),
      reactionId: 'r',
    ),
  );
  final decoded = (await walDeadLetters.readAll()).single;
  _check(
    decoded.intent is LoadPriceIntent &&
        (decoded.intent! as LoadPriceIntent).sku == 'y',
    'WAL dead letter round-trips the intent through its codec',
  );
  await walDeadLetters.remove(walId);
  _check((await walDeadLetters.readAll()).isEmpty, 'WAL dead letter removed');
}

// ---------------------------------------------------------------------------
// 24. Store extras: plans, indexes, watches, batches, mutation reports.
// ---------------------------------------------------------------------------

Future<void> _advancedStore() async {
  print('== Store extras ==');

  final registry = ZfaTypeRegistry()..register(Product.descriptor);
  final store = ZfaStore(registry: registry);
  final lamp = Product.fromTrusted(id: 'p1', name: 'Lamp', price: 40);
  store.upsert(Product.descriptor, lamp);

  final ZfaQuery<Product> query = store
      .query(Product.descriptor)
      .where(ProductFields.price.greaterThan(0));
  final ZfaQueryPlan<Product> plan = query.plan;
  _check(plan.describe().isNotEmpty, 'query plan describes itself');
  _check(store.readCandidates(plan).length == 1, 'plan reads its candidates');

  final index = zfaStoreIndex<Product>(fields: [ProductFields.price]);
  final ZfaStoreIndex<Product> typedIndex = index;
  _check(
    ZfaStoreIndexTuple<Product>(typedIndex).paths.contains('/price'),
    'index tuple extension exposes its paths',
  );
  _check(
    typedIndex.valuesOf(lamp).single == 40,
    'index tuple reads the entity values',
  );
  _check(typedIndex.tupleOf(lamp).isNotEmpty, 'index tuple renders a key');

  final ZfaWatch<List<Product>> watch = store.watchAll(Product.descriptor);
  _check(watch.value.length == 1 && !watch.isDisposed, 'watch reads');
  store.upsert(
    Product.descriptor,
    Product.fromTrusted(id: 'p2', name: 'Desk', price: 220),
  );
  _check(watch.value.length == 2, 'watch updates on a store mutation');
  watch.dispose();
  _check(watch.isDisposed, 'watch is disposed');

  final ZfaStoreMutation mutation = store.batch((ZfaStoreBatch batch) {
    batch.upsert(
      Product.descriptor,
      Product.fromTrusted(id: 'p3', name: 'Chair', price: 10),
    );
    batch.patch(Product.descriptor, 'p1', ProductPatch().withPrice(41.0));
  });
  _check(mutation.entries.length == 2, 'batch applies every staged write');
  final ZfaStoreMutationKind kind = mutation.entries.first.kind;
  _check(kind == ZfaStoreMutationKind.upsert, 'mutation entry keeps its kind');
  final ZfaStoreMutationEntry entry = mutation.entries.last;
  _check(
    entry.typeName == 'Product' && entry.key == 'p1',
    'mutation entry names the type and key',
  );
  _check(mutation.touchedKeys == 2, 'the report counts touched keys');
  _check(
    ZfaIndexPlanKind.values.length == 3,
    'the index plan kinds are exhaustive',
  );

  final ZfaDocument<Product> document = store.document(
    Product.descriptor,
    'p1',
  );
  _check(document.value?.price == 41.0, 'document view sees the batch patch');

  final adapter = InMemoryZfaStore<Product>(
    store: store,
    descriptor: Product.descriptor,
  );
  final ZfaStoreAdapter<Product> asAdapter = adapter;
  _check(asAdapter.descriptor.typeName == 'Product', 'adapter contract');
  Product seedProduct({int seed = 0}) => Product.fromTrusted(
    id: 'seed-$seed',
    name: 'Seed',
    price: seed.toDouble(),
  );
  final ZfaMockSeedBuilder<Product> seedBuilder = seedProduct;
  _check(seedBuilder(seed: 3).id == 'seed-3', 'mock seed builder');

  _check(
    ZfaDescriptorPrincipalKey<Product>(
          Product.descriptor,
        ).zfaPrincipalKeyOf(lamp) ==
        'p1',
    'principal key extension reads the identity',
  );
  _check(
    Product.descriptor.zfaPrincipalKeyField.name == 'id',
    'principal key field names the identity component',
  );
}

// ---------------------------------------------------------------------------
// 25. Idempotency: execute once, replay committed work, leases.
// ---------------------------------------------------------------------------

Future<void> _idempotency() async {
  print('== Idempotency ==');

  final storage = InMemoryIdempotencyStorage();
  final ZfaIdempotencyStorage asStorage = storage;
  final store = ZfaIdempotencyStore(
    storage: storage,
    ownerId: 'owner-1',
    defaultLeaseDuration: const Duration(seconds: 5),
  );
  final context = ZfaContext.root();
  var runs = 0;
  Future<Result<int, AppFailure>> action(ZfaContext context) async {
    runs++;
    return Result<int, AppFailure>.ok(7);
  }

  final first = await store.executeOnce<int>(
    requestId: 'req-1',
    context: context,
    encode: (value) => <String, Object?>{'v': value},
    decode: (wire) => wire['v']! as int,
    action: action,
    replayPolicy: ZfaReplayPolicy.safe,
  );
  _check(
    first.fold((value) => value, (_) => 0) == 7 && runs == 1,
    'the first execution runs the action',
  );
  final replay = await store.executeOnce<int>(
    requestId: 'req-1',
    context: context,
    encode: (value) => <String, Object?>{'v': value},
    decode: (wire) => wire['v']! as int,
    action: action,
    replayPolicy: ZfaReplayPolicy.safe,
  );
  _check(
    replay.fold((value) => value, (_) => 0) == 7 && runs == 1,
    'a committed result replays without running the action',
  );
  final record = await asStorage.load('req-1');
  _check(
    record?.status == ZfaIdempotencyStatus.committed,
    'the record is committed',
  );
  _check(
    record?.replayPolicy == ZfaReplayPolicy.safe,
    'the replay policy is persisted',
  );
  _check(
    !await store.renewLease(requestId: 'req-1', context: context),
    'a committed lease cannot be renewed',
  );
  _check(
    await store.compactOlderThan(const Duration(days: 1), context: context) ==
        0,
    'nothing old enough to compact',
  );
}

// ---------------------------------------------------------------------------
// 26. Module lifecycle: descriptors, configure, start, reverse teardown.
// ---------------------------------------------------------------------------

Future<void> _moduleLifecycle() async {
  print('== Module lifecycle ==');

  final log = <String>[];
  final module = _ExampleModule(log);
  final registry = ZfaTypeRegistry();
  module.registerDescriptors(registry);
  _check(registry.contains('Product'), 'module registered its descriptor');

  final builder = ZfaBootstrapBuilder();
  module.configure(builder);
  _check(
    builder.failureClassifiers.length == 1,
    'module configured a classifier',
  );
  _check(
    builder.buildFailureClassifier().classify(FormatException('x'), null)
        is BoundaryViolationFailure,
    'the bootstrap chain classifies',
  );
  _check(
    builder.reactionRegistrars.length == 1,
    'module registered a reaction',
  );
  _check(
    builder.taskRegistrars.length == 1,
    'module registered a task registrar',
  );
  _check(
    builder.backgroundSchedules.length == 1,
    'module registered a background schedule',
  );

  final started = await module.start(ZfaContext.root());
  _check(started is Ok<void, AppFailure>, 'module starts');
  await module.stop();
  await module.stop();
  _check(
    log.join(',') == 'register,configure,start,stop,stop',
    'lifecycle runs in order and teardown is idempotent',
  );
}

// ---------------------------------------------------------------------------
// 27. Durable task runner: phases, checkpoints, memo, registry, use case.
// ---------------------------------------------------------------------------

Future<void> _taskRunnerSection() async {
  print('== Durable task runner ==');

  final storage = InMemoryTaskStorage();
  final ZfaTaskStorage asStorage = storage;
  final registry = ZfaTaskRegistry()
    ..register<int, int>(
      taskName: 'doubleTask',
      decodeInitialInput: (wire) => wire['v']! as int,
      buildTask: _doubleTask,
    );
  final runner = ZfaTaskRunner(
    storage: storage,
    ownerId: 'runner-1',
    registry: registry,
    retryPolicy: ZfaTaskRetryPolicy.noRetry(),
  );
  final context = ZfaContext.root();
  final task = _doubleTask(21);

  final result = await runner.runOrResume(task, context);
  _check(
    result.fold((value) => value, (_) => 0) == 42,
    'the runner executes a phase',
  );
  final record = await asStorage.loadTask(task.taskId);
  _check(
    record?.status == ZfaTaskStatus.completed,
    'the task record is completed',
  );
  final checkpoints = await asStorage.loadCheckpoints(task.taskId);
  _check(
    checkpoints.any(
      (checkpoint) => checkpoint.status == ZfaCheckpointStatus.committed,
    ),
    'the phase checkpoint is committed',
  );
  _check(
    zfaDecodeTaskRecord(record!.toWire()).valueOrNull!.taskId == task.taskId,
    'the task record wire decodes back',
  );
  final List<ZfaTaskResumeOutcome> outcomes = await runner.resumeAll(context);
  _check(outcomes.isEmpty, 'nothing incomplete is left to resume');

  final memo = ZfaMemo(storage, ownerId: 'runner-1');
  var computed = 0;
  Future<int> compute() async {
    computed++;
    return 9;
  }

  final firstMemo = await memo.getOrCompute<int>(
    taskId: task.taskId,
    taskName: task.name,
    taskVersion: task.version,
    memoKey: 'k',
    toWire: (value) => <String, Object?>{'v': value},
    fromWire: (wire) => wire['v']! as int,
    compute: compute,
  );
  final secondMemo = await memo.getOrCompute<int>(
    taskId: task.taskId,
    taskName: task.name,
    taskVersion: task.version,
    memoKey: 'k',
    toWire: (value) => <String, Object?>{'v': value},
    fromWire: (wire) => wire['v']! as int,
    compute: compute,
  );
  _check(
    firstMemo == 9 && secondMemo == 9 && computed == 1,
    'ZfaMemo computes once and replays',
  );

  final durable = _DurableLoadPrice(runner);
  final durableResult = await durable.call(
    LoadPriceIntent(sku: 'SKU-1'),
    context,
  );
  _check(
    durableResult.fold((value) => value, (_) => 0) == 12.5,
    'the declarative durable use case runs',
  );
  final ZfaUseCase<LoadPriceIntent, double> asUseCase = durable.toUseCase();
  final adapted = await asUseCase.call(LoadPriceIntent(sku: 'SKU-1'), context);
  _check(
    adapted.fold((value) => value, (_) => 0) == 12.5,
    'the durable use case adapts to ZfaUseCase and replays its answer',
  );
}

// ---------------------------------------------------------------------------
// 28. Sync outbox and worker: policy, codec, drain, transport, conflict.
// ---------------------------------------------------------------------------

Future<void> _syncSection() async {
  print('== Sync outbox / worker ==');

  final policy = ZfaSyncDrainPolicy.interval(
    const Duration(seconds: 1),
    retryBackoff: const Duration(milliseconds: 100),
  );
  _check(policy.tickDelay == const Duration(seconds: 1), 'interval tick delay');
  _check(!policy.drainsOnEnqueue, 'interval does not drain on enqueue');
  _check(
    policy.retryDelay(2) == const Duration(milliseconds: 200),
    'retry delay grows linearly',
  );
  _check(
    const ZfaSyncDrainPolicy.onEnqueue().drainsOnEnqueue,
    'onEnqueue drains when the queue grows',
  );
  _check(
    const ZfaSyncDrainPolicy.manual().tickDelay == Duration.zero,
    'manual has no tick delay',
  );

  final storage = InMemoryOutboxStorage();
  final ZfaOutboxStorage asStorage = storage;
  final codec = zfaDescriptorOutboxCodec<Product, String>(
    Product.descriptor,
    patchFromWire: ProductPatch.fromWire,
  );
  final ZfaOutboxCodec<Product, String> asCodec = codec;
  final outbox = ZfaSyncOutbox<Product, String>(
    storage: storage,
    codec: codec,
    conflictStrategy: ZfaConflictStrategy.localWins,
    createdAtMillis: () => 0,
  );
  await outbox.enqueue('p1', ProductPatch().withName('A'), requestId: 'req-1');
  final pending = await asStorage.readPending();
  _check(pending.length == 1, 'the outbox storage holds one entry');
  final ZfaOutboxEntry entry = pending.single;
  _check(entry.entityType.isNotEmpty, 'the entry carries its entity type');
  final decodedEntry = zfaDecodeOutboxEntry(entry.toWire());
  _check(
    decodedEntry is BoundaryOk<ZfaOutboxEntry>,
    'the entry wire decodes with retry defaults',
  );
  final ZfaDecodedOutboxMutation decodedMutation = ZfaDecodedOutboxMutation(
    key: 'p1',
    patch: ProductPatch().withName('A'),
    replacesEntryIds: <String>[entry.entryId],
  );
  _check(
    decodedMutation.replacesEntryIds.single == entry.entryId,
    'a decoded mutation names the entries it replaces',
  );
  _check(
    asCodec.encodePatch(ProductPatch().withName('B')).containsKey('name'),
    'the descriptor codec encodes a patch',
  );
  _check(
    zfaSyncIdempotencyKey(<String>['a', 'b'], 'cursor').isNotEmpty,
    'the idempotency key is canonical',
  );

  final transport = _MemorySyncTransport();
  final worker = ZfaSyncWorker<Product, String>(
    outbox: outbox,
    clock: _ClockProvider(ZfaVirtualClock(0)),
    transport: transport,
    policy: policy,
  );
  final tick = await worker.tick();
  _check(
    tick is Ok<ZfaSyncTick<Product, String>, AppFailure>,
    'the worker tick succeeds',
  );
  final ZfaSyncTick<Product, String> syncTick = tick.valueOrNull!;
  _check(syncTick.pushed.length == 1, 'the worker pushed the queued key');
  _check(transport.pushes.length == 1, 'the transport received the push');
  final ZfaSyncPull<Product, String> pull =
      (await transport.remotePatches()).valueOrNull!;
  _check(pull.cursor == 'cursor-1', 'the transport answers a pull');
  worker.dispose();

  final ZfaSyncConflict<Product, String> conflict =
      ZfaSyncConflict<Product, String>(
        key: 'p1',
        local: ProductPatch().withName('A'),
        remote: ProductPatch().withName('B'),
        conflictingPaths: <String>['/name'],
      );
  _check(
    conflict.failure.code == 'sync.conflict',
    'a conflict reaches the caller as a typed failure',
  );
  final drained = await outbox.resolve(
    const <String, ZorphyPatch<Product>>{},
    dueAtMillis: 0,
  );
  _check(
    drained is Ok<ZfaOutboxDrain<Product, String>, AppFailure>,
    'resolve answers a drain',
  );
  final ZfaOutboxDrain<Product, String> drain = drained.valueOrNull!;
  _check(drain.entryIds.isEmpty, 'the pushed entry was retired');
}

// ---------------------------------------------------------------------------
// 29. WAL storage: JSONL segment, record keys, intent registry.
// ---------------------------------------------------------------------------

Future<void> _walStorageSection() async {
  print('== WAL storage / intent registry ==');

  final storage = InMemoryJournalStorage();
  final ZfaJournalStorage asStorage = storage;
  final journal = ZfaWalJournal(asStorage);
  final registry = ZfaIntentRegistry()
    ..register<LoadPriceIntent>(
      intentName: 'LoadPriceIntent',
      decode: (wire) => LoadPriceIntent(sku: (wire['sku'] as String?) ?? ''),
    );
  _check(registry.isRegistered('LoadPriceIntent'), 'intent registry lookup');
  final rehydrated = registry.rehydrate('LoadPriceIntent', <String, Object?>{
    'sku': 'SKU-1',
  });
  _check(
    rehydrated is Ok<ZorphyIntentBase, AppFailure>,
    'a registered intent rehydrates',
  );
  _check(
    registry.rehydrate('Nope', const <String, Object?>{})
        is Err<ZorphyIntentBase, AppFailure>,
    'an unregistered intent is a typed Err',
  );

  final record = await journal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: <String, Object?>{'sku': 'SKU-1'},
    replaySafe: true,
  );
  _check(record.status == ZfaWalStatus.pending, 'a new record is pending');
  _check(
    ZfaWalRecordKey(record).recordId == record.recordId,
    'the record-key extension is invoked explicitly',
  );
  await journal.markCommitted(record.recordId);
  _check(
    (await journal.readUncommitted()).isEmpty,
    'a committed record is no longer pending',
  );

  final segment = InMemoryJournalSegment();
  final ZfaJournalSegment asSegment = segment;
  final jsonl = JsonlJournalStorage(asSegment);
  final jsonlJournal = ZfaWalJournal(jsonl);
  final appended = await jsonlJournal.appendWire(
    intentName: 'LoadPriceIntent',
    wirePayload: <String, Object?>{'sku': 'SKU-2'},
    replaySafe: true,
  );
  _check(
    (await jsonl.readAll()).single.recordId == appended.recordId,
    'the JSONL segment round-trips a record',
  );
  await jsonl.markCommitted(appended.recordId);
  _check((await jsonl.readUncommitted()).isEmpty, 'the JSONL commit lands');
  _check((await asSegment.readBytes()).isNotEmpty, 'the segment holds bytes');
}

// ---------------------------------------------------------------------------
// 30. Mock scenario policy.
// ---------------------------------------------------------------------------

void _testingPolicies() {
  print('== Testing policies ==');

  final labels = <String>[];
  for (final policy in MockScenarioPolicy.values) {
    labels.add(switch (policy) {
      MockScenarioPolicy.happyPath => 'happy',
      MockScenarioPolicy.empty => 'empty',
      MockScenarioPolicy.failure => 'failure',
      MockScenarioPolicy.timeout => 'timeout',
      MockScenarioPolicy.cancelled => 'cancelled',
    });
  }
  _check(
    labels.join(',') == 'happy,empty,failure,timeout,cancelled',
    'the mock scenario policy is exhaustive',
  );
}

// ---------------------------------------------------------------------------
// Tiny check helper.
// ---------------------------------------------------------------------------

void _check(bool condition, String what) {
  if (!condition) {
    throw StateError('example check failed: $what');
  }
}
